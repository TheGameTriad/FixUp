import asyncio
import base64
import hashlib
import json
import os
import re
import uuid
from datetime import datetime, timezone
from typing import AsyncIterator, Literal, Optional

from dotenv import load_dotenv
import edge_tts
from faster_whisper import WhisperModel
from pydantic import BaseModel, Field

from analytics import log_prediction as _log_prediction_sync, add_to_review_queue
from openrouter_client import OPENROUTER_MODEL, send_chat_completion


def _log_sync_get_id(data: dict) -> int | None:
    return _log_prediction_sync(data)


def _log(data: dict) -> asyncio.Task | None:
    """
    Fire-and-forget analytics log. Returns the asyncio.Task so callers can
    await the row id when they need it for background validation.
    """
    try:
        return asyncio.get_event_loop().create_task(asyncio.to_thread(_log_sync_get_id, data))
    except RuntimeError:
        _log_prediction_sync(data)
        return None
from classifier import (
    local_classify,
    detect_language_type,
    check_input_quality,
    validate_intent,
    compute_adaptive_threshold,
)


async def _background_validate(
    prediction_id: int,
    input_text: str,
    local_category: str,
    local_confidence: float,
) -> None:
    """
    Called after a high-confidence local prediction is already returned to the user.
    Runs Gemini silently to check if it agrees with the local classifier.

    AGREE  → no action (positive signal already in predictions row via used_llm=False)
    DISAGREE → adds row to review_queue for admin resolution before any retraining.

    Gemini is never trusted blindly — humans confirm mismatches in the admin panel.
    """
    try:
        loop = asyncio.get_event_loop()
        job_data = await loop.run_in_executor(None, _cached_gemini_classify, input_text)
        if not job_data or job_data.get("status") != "VALID":
            return

        gemini_category   = job_data.get("category")
        gemini_confidence = job_data.get("confidence") or 0.0

        if gemini_category and gemini_category != local_category:
            add_to_review_queue(
                prediction_id=prediction_id,
                input_text=input_text,
                local_category=local_category,
                local_confidence=local_confidence,
                gemini_category=gemini_category,
                gemini_confidence=gemini_confidence,
            )
    except Exception as e:
        print(f"WARNING Background validation error: {e}")

# ---------------------------------------------------------------------------
# Gemini result cache — avoids duplicate API calls for identical cleaned text
# ---------------------------------------------------------------------------
_GEMINI_CACHE: dict[str, Optional[dict]] = {}
_GEMINI_CACHE_MAX = 512


def _gemini_cache_key(text: str) -> str:
    return hashlib.sha256(text.encode()).hexdigest()


def _cached_gemini_classify(text: str) -> Optional[dict]:
    key = _gemini_cache_key(text)
    if key in _GEMINI_CACHE:
        return _GEMINI_CACHE[key]
    result = process_with_gemini(text)
    if len(_GEMINI_CACHE) >= _GEMINI_CACHE_MAX:
        _GEMINI_CACHE.pop(next(iter(_GEMINI_CACHE)))
    _GEMINI_CACHE[key] = result
    return result


def _normalize_llm_json(text: str) -> str:
    cleaned = text.strip()
    # Strip markdown code fences
    if cleaned.startswith("```"):
        cleaned = re.sub(r"^```(?:json)?\s*", "", cleaned)
        cleaned = re.sub(r"\s*```$", "", cleaned)
        cleaned = cleaned.strip()
    # Extract first JSON object if model added preamble/postamble text
    match = re.search(r'\{[\s\S]*\}', cleaned)
    if match:
        cleaned = match.group(0)
    return cleaned.strip()

# ---------------------------------------------------------------------------
# Configuration
# ---------------------------------------------------------------------------
load_dotenv()
OPENROUTER_API_KEY = os.getenv("OPENROUTER_API_KEY")
TTS_VOICE        = "ur-PK-AsadNeural"

# Suggestion #9 — Whisper language hint.
# Default "ur" (Urdu) for Pakistan market: skips Whisper's auto-detect step,
# improving both speed and accuracy on Urdu/code-switched audio.
# Set WHISPER_LANGUAGE="" in .env to restore full auto-detection.
WHISPER_LANGUAGE: str = os.getenv("WHISPER_LANGUAGE", "ur")

# Suggestion #8 — Fallback rate gate.
# Warn in console when >5% of Urdu summary requests use the template fallback.
_FALLBACK_WARNING_THRESHOLD = 0.05

try:
    print("Loading Whisper model (small)...")
    WHISPER_MODEL = WhisperModel("small", device="cpu", compute_type="int8")
    print(f"Whisper model loaded. Language hint: '{WHISPER_LANGUAGE or 'auto'}'")
except Exception as e:
    print(f"WARNING Whisper Load Error: {e}")
    WHISPER_MODEL = None


def is_ready() -> bool:
    """Returns True only when all models are loaded and usable."""
    return WHISPER_MODEL is not None and bool(OPENROUTER_API_KEY)


# ---------------------------------------------------------------------------
# Schemas
# ---------------------------------------------------------------------------
HandymanCategory = Literal["Plumber", "Electrician", "Carpenter", "Painter", "AC Technician"]
StatusType       = Literal["VALID", "INVALID", "UNCLEAR"]


class JobResponse(BaseModel):
    status:          StatusType               = Field(description="Validity of the request.")
    refusal_reason:  Optional[str]            = Field(None, description="Reason if INVALID or UNCLEAR.")
    category:        Optional[HandymanCategory] = Field(None, description="Professional category.")
    urdu_summary:    Optional[str]            = Field(None, description="1 Urdu sentence, max 10-12 words, Nastaliq.")
    confidence:      Optional[float]          = Field(None, description="Classification confidence 0.0–1.0.")


_GEMINI_SYSTEM_PROMPT = (
    "You are FixUp's AI dispatcher for home repair and construction services in Pakistan. "
    "Analyze the user's input text (transcribed from speech — may contain STT errors).\n\n"
    "STEPS:\n"
    "1. VALIDATE: Is this a genuine request for home repair, maintenance, or construction?\n"
    "   - Gibberish / silence → status: INVALID\n"
    "   - Vague / greeting / observation with no actionable intent → status: UNCLEAR\n"
    "   - NOTE: STT errors are common (e.g. 'likh' may mean 'leak', 'van' may mean 'fan').\n"
    "     Use context to infer intent even when individual words seem wrong.\n"
    "2. CLASSIFY: If VALID, assign ONE: Plumber, Electrician, Carpenter, Painter, AC Technician.\n"
    "3. CONFIDENCE: Set 0.0–1.0 reflecting certainty.\n"
    "4. SUMMARIZE: Write EXACTLY 1 Urdu sentence in Nastaliq. MAXIMUM 10-12 words.\n"
    "   Example: 'کچن کے پائپ میں لیک ہے'\n\n"
    "VOCABULARY RULES — CRITICAL:\n"
    "   Use modern Pakistani loanwords, NOT classical/literary Urdu equivalents:\n"
    "   ✓ لیک (leak)       ✗ ٹپکنا / رسنا / چونا\n"
    "   ✓ پائپ (pipe)      ✗ نلی\n"
    "   ✓ سوئچ (switch)    ✗ بجلی کا بٹن\n"
    "   ✓ فین/پنکھا (fan)  ✗ بادبیزہ\n"
    "   ✓ اے سی (AC)       ✗ مکیف ہوا\n"
    "   ✓ وائرنگ (wiring)  ✗ تاریں\n"
    "   ✓ کچن (kitchen)    ✓ باتھ روم (bathroom)\n"
    "   Sound like everyday spoken Pakistani Urdu. NO explanation, NO extra sentences.\n\n"
    "CRITICAL: Return ONLY valid JSON matching the schema. No markdown, no extra keys, no extra text."
)

# ---------------------------------------------------------------------------
# Preprocessing
# ---------------------------------------------------------------------------

# Roman Urdu spelling variants + STT phonetic confusions → canonical form
# Tier 2 phonetic confusions: common Whisper mishearings for Pakistani Urdu speakers
_ROMAN_URDU_NORMALIZATIONS: list[tuple[re.Pattern, str]] = [
    # Spelling variants
    (re.compile(r'\bpani\b',        re.IGNORECASE), 'paani'),
    (re.compile(r'\bnalkay\b',      re.IGNORECASE), 'nalka'),
    (re.compile(r'\bnalkey\b',      re.IGNORECASE), 'nalka'),
    (re.compile(r'\bnulka\b',       re.IGNORECASE), 'nalka'),
    (re.compile(r'\bnalika\b',      re.IGNORECASE), 'nalka'),
    (re.compile(r'\bkharap\b',      re.IGNORECASE), 'kharab'),
    (re.compile(r'\bkhraab\b',      re.IGNORECASE), 'kharab'),
    (re.compile(r'\bbijlee\b',      re.IGNORECASE), 'bijli'),
    (re.compile(r'\bbegli\b',       re.IGNORECASE), 'bijli'),
    (re.compile(r'\bdirwaza\b',     re.IGNORECASE), 'darwaza'),
    (re.compile(r'\bdrvaza\b',      re.IGNORECASE), 'darwaza'),
    (re.compile(r'\bdarvaza\b',     re.IGNORECASE), 'darwaza'),
    (re.compile(r'\blite\b',        re.IGNORECASE), 'light'),
    (re.compile(r'\bpankha\b',      re.IGNORECASE), 'fan'),
    # STT phonetic confusions — Urdu-accented English words misheard by Whisper
    (re.compile(r'\blikh\b',        re.IGNORECASE), 'leak'),   # "leak" → "likh" (most common)
    (re.compile(r'\blik\b',         re.IGNORECASE), 'leak'),   # "leak" → "lik"
    (re.compile(r'\bleek\b',        re.IGNORECASE), 'leak'),   # "leek" (vegetable homophone)
    (re.compile(r'\bvan\b(?!\s+go)',re.IGNORECASE), 'fan'),    # "fan" → "van" (v/f confusion)
    (re.compile(r'\bfun\b',         re.IGNORECASE), 'fan'),    # "fan" → "fun"
    (re.compile(r'\bpeep\b',        re.IGNORECASE), 'pipe'),   # "pipe" → "peep"
    (re.compile(r'\bpype\b',        re.IGNORECASE), 'pipe'),   # "pipe" → "pype"
    (re.compile(r'\bpaip\b',        re.IGNORECASE), 'pipe'),   # "pipe" (Urdu phonetic spelling)
    (re.compile(r'\bswitch\s*off\b',re.IGNORECASE), 'switch'), # preserve compound
    (re.compile(r'\bsvitch\b',      re.IGNORECASE), 'switch'), # "switch" → "svitch"
    (re.compile(r'\bswatch\b',      re.IGNORECASE), 'switch'), # "switch" → "swatch"
    (re.compile(r'\btuta\b',        re.IGNORECASE), 'toot'),   # "toot" (broken) → "tuta"
    (re.compile(r'\btoota\b',       re.IGNORECASE), 'toot'),
    (re.compile(r'\bblock\b',       re.IGNORECASE), 'band'),   # "band" (blocked) — English equivalent
]


def preprocess_text(text: str) -> str:
    """Lowercase, normalize Roman Urdu variants, strip STT filler words, collapse whitespace."""
    text = text.lower()
    text = re.sub(r'\b(um|uh|hmm|ah|err|like|you know)\b', '', text, flags=re.IGNORECASE)
    for pattern, replacement in _ROMAN_URDU_NORMALIZATIONS:
        text = re.sub(pattern, replacement, text)
    return re.sub(r'\s+', ' ', text).strip()

# ---------------------------------------------------------------------------
# Transcription — suggestion #9 (language hint) + async (suggestion #2)
# ---------------------------------------------------------------------------

class TranscriptionResult:
    """Wraps Whisper output so callers get text AND detected language metadata."""
    __slots__ = ("text", "language", "language_probability")

    def __init__(self, text: str, language: str, language_probability: float):
        self.text                = text
        self.language            = language
        self.language_probability = language_probability

    def __bool__(self) -> bool:
        return bool(self.text)


def _transcribe_sync(file_path: str) -> TranscriptionResult:
    """
    Blocking Whisper call — runs in a thread pool via run_in_executor.

    WHISPER_LANGUAGE env var (default "ur"):
      - Non-empty  → passed as language hint, skips auto-detection (faster, more accurate for known language)
      - Empty ""   → full auto-detection (slower, use when language is genuinely unknown)

    info.language and info.language_probability are logged for analytics even
    when a hint is forced, so we can verify the hint is correct over time.
    """
    if not WHISPER_MODEL:
        return TranscriptionResult("", "unknown", 0.0)

    lang_hint = WHISPER_LANGUAGE if WHISPER_LANGUAGE else None
    segments, info = WHISPER_MODEL.transcribe(file_path, beam_size=5, language=lang_hint)
    text = "".join(seg.text for seg in segments).strip()
    return TranscriptionResult(text, info.language, round(info.language_probability, 4))


async def transcribe_audio_file(file_path: str) -> TranscriptionResult:
    """Internal function only - used to get text for Gemini"""
    try:
        loop = asyncio.get_event_loop()
        return await loop.run_in_executor(None, _transcribe_sync, file_path)
    except Exception as e:
        print(f"ERROR Whisper Error: {e}")
        return TranscriptionResult("", "unknown", 0.0)

# ---------------------------------------------------------------------------
# Gemini — sync calls wrapped in executor to avoid blocking the event loop
# ---------------------------------------------------------------------------

def _gemini_classify_sync(user_text: str) -> Optional[dict]:
    """Full classify+summarize call via OpenRouter. Blocking — use via run_in_executor."""
    if not OPENROUTER_API_KEY or not user_text:
        return None
    response_text = send_chat_completion(
        api_key=OPENROUTER_API_KEY,
        model=OPENROUTER_MODEL,
        messages=[
            {"role": "system", "content": _GEMINI_SYSTEM_PROMPT},
            {"role": "user", "content": user_text},
        ],
        temperature=0.1,
        max_tokens=300,
        response_format={"type": "json_object"},
    )
    normalized = _normalize_llm_json(response_text)
    try:
        return JobResponse.model_validate_json(normalized).model_dump()
    except Exception as parse_err:
        print(f"ERROR DeepSeek parse failed. raw='{response_text[:300]}' error={parse_err}")
        # Try manual JSON parse as fallback
        try:
            raw = json.loads(normalized)
            # Coerce category to a valid literal if possible
            cat = raw.get("category", "")
            valid_cats = ["Plumber", "Electrician", "Carpenter", "Painter", "AC Technician"]
            if cat not in valid_cats:
                # Try case-insensitive match
                matched = next((c for c in valid_cats if c.lower() == cat.lower()), None)
                raw["category"] = matched  # None if no match
            status = raw.get("status", "")
            if status not in ("VALID", "INVALID", "UNCLEAR"):
                raw["status"] = "UNCLEAR"
            return raw
        except Exception:
            return None


def process_with_gemini(user_text: str) -> Optional[dict]:
    """Full Gemini pipeline: validates, classifies, scores confidence, and summarizes in Urdu."""
    try:
        return _gemini_classify_sync(user_text)
    except Exception as e:
        print(f"ERROR OpenRouter classify error ({type(e).__name__}): {e}")
        return None


def _gemini_summary_sync(text: str, category: str) -> tuple[str, bool]:
    """
    Lightweight LLM call — summary only, no classification.
    Returns (urdu_summary, used_fallback).
    Blocking — use via run_in_executor.
    """
    safe_cat = category or "خدمت"
    fallback = f"آپ کی {safe_cat} سروس کی درخواست موصول ہو گئی ہے۔"
    if not OPENROUTER_API_KEY:
        return fallback, True

    prompt = (
        f"Task: Write ONE short Urdu sentence (Nastaliq script, max 12 words) "
        f"describing this home repair problem.\n"
        f"Problem: {text}\n"
        f"Category: {safe_cat}\n\n"
        f"Rules:\n"
        f"- Output ONLY the Urdu sentence. No English. No quotes. No explanation.\n"
        f"- Describe the SPECIFIC problem, not a generic message.\n"
        f"- Use modern Pakistani loanwords: پائپ نہ نلی, لیک نہ ٹپکنا, اے سی نہ مکیف\n"
        f"- Example for 'toilet flush nahin chal raha': ٹائلیٹ کا فلش کام نہیں کر رہا"
    )
    response_text = send_chat_completion(
        api_key=OPENROUTER_API_KEY,
        model=OPENROUTER_MODEL,
        messages=[
            {"role": "system", "content": "You are a Pakistani Urdu translator. Output ONLY a single Urdu sentence in Nastaliq script. Never output English, never output explanations."},
            {"role": "user",   "content": prompt},
        ],
        temperature=0.1,
        max_tokens=80,
    )
    # Strip common DeepSeek artifacts: markdown bold, surrounding quotes
    summary = response_text.strip().strip('"\"').replace("**", "").strip()
    if not summary:
        return fallback, True
    return summary, False


async def _get_urdu_summary(text: str, category: str) -> tuple[str, bool]:
    """
    Async wrapper around _gemini_summary_sync.
    Returns (urdu_summary, used_fallback).

    Suggestion #8 — fallback gate:
    Logs a console warning whenever a fallback fires.
    The analytics DB tracks fallback_rate; if >5% you'll see fallback_warning=true
    in /admin/stats — that's the signal to investigate Gemini connectivity.
    """
    safe_cat = category or "خدمت"
    fallback_text = f"آپ کی {safe_cat} سروس کی درخواست موصول ہو گئی ہے۔ ہم جلد ایک ماہر بھیجیں گے۔"
    try:
        loop = asyncio.get_event_loop()
        summary, used_fallback = await loop.run_in_executor(
            None, _gemini_summary_sync, text, category
        )
        if used_fallback:
            print(
                f"WARNING Urdu summary fallback fired for category '{category}'. "
                f"Check /admin/stats summary_fallback_rate. If >5%, Gemini connectivity may be degraded."
            )
        return summary, used_fallback
    except Exception as e:
        print(f"WARNING Gemini Summary Error: {e} - using fallback template.")
        return fallback_text, True

# ---------------------------------------------------------------------------
# TTS
# ---------------------------------------------------------------------------

async def generate_audio_base64(text: str) -> Optional[str]:
    """Generates audio, converts to Base64, cleans up file."""
    if not text or not text.strip():
        print("ERROR EdgeTTS: received empty text, skipping TTS generation.")
        return None
    temp_filename = f"temp_{uuid.uuid4().hex}.mp3"
    try:
        communicate = edge_tts.Communicate(text.strip(), TTS_VOICE)
        await communicate.save(temp_filename)
        with open(temp_filename, "rb") as f:
            audio_b64 = base64.b64encode(f.read()).decode("utf-8")
        os.remove(temp_filename)
        return audio_b64
    except Exception as e:
        print(f"ERROR EdgeTTS Error: {e}")
        if os.path.exists(temp_filename):
            os.remove(temp_filename)
        return None


async def generate_audio_stream(text: str) -> AsyncIterator[bytes]:
    """Streams raw MP3 audio bytes from Edge TTS as they are generated."""
    if not text or not text.strip():
        print("ERROR EdgeTTS Stream: received empty text, skipping TTS stream.")
        return
    try:
        communicate = edge_tts.Communicate(text.strip(), TTS_VOICE)
        async for chunk in communicate.stream():
            if chunk["type"] == "audio":
                yield chunk["data"]
    except Exception as e:
        print(f"ERROR EdgeTTS Stream Error: {e}")

# ---------------------------------------------------------------------------
# SSE helper
# ---------------------------------------------------------------------------

def _make_sse(event: str, data: dict | str) -> str:
    payload = data if isinstance(data, str) else json.dumps(data, ensure_ascii=False)
    return f"event: {event}\ndata: {payload}\n\n"

# ---------------------------------------------------------------------------
# Shared routing — suggestion #7 (calibration) + #8 (fallback tracking)
# ---------------------------------------------------------------------------

async def _run_routing(cleaned_text: str) -> dict:
    """
    Full hybrid pipeline: quality gate → intent gate → local classify → adaptive routing → Gemini fallback.

    Always-present keys in returned dict (used by all three orchestrators):
        language_type, intent_type, rejection_stage, input_quality_reason,
        local_category, local_confidence, adaptive_threshold (when reached)

    On success adds:
        final_category, final_confidence, urdu_summary, used_llm, source,
        gemini_category, gemini_confidence, summary_fallback

    On failure adds:
        error_response: {status, message}
    """
    # ── Stage 1: Language detection ──────────────────────────────────────────
    lang_type = detect_language_type(cleaned_text)

    # ── Stage 2: Input quality gate ──────────────────────────────────────────
    is_quality_ok, quality_reason = check_input_quality(cleaned_text)
    if not is_quality_ok:
        if quality_reason == "too_short":
            msg = "Your request is too short. Please describe the problem in at least a few words (e.g. 'my kitchen pipe is leaking')."
        else:
            msg = "Your request doesn't contain enough detail. Please describe the specific issue you need help with."
        return {
            "error_response":      {"status": "UNCLEAR", "message": msg},
            "local_category":      None,
            "local_confidence":    0.0,
            "language_type":       lang_type,
            "intent_type":         "none",
            "rejection_stage":     "quality",
            "input_quality_reason": quality_reason,
            "adaptive_threshold":  None,
        }

    # ── Stage 3: Intent validation ───────────────────────────────────────────
    # SOFT gate: if intent keywords are absent (e.g. STT misheard "leak" as "likh"),
    # do NOT hard-reject — route directly to Gemini which handles context and
    # STT noise far better than keyword matching.
    # Only the quality gate (< 3 words / no meaningful content) is a hard reject.
    has_intent, intent_type = validate_intent(cleaned_text, lang_type)
    if not has_intent:
        loop = asyncio.get_event_loop()
        try:
            job_data = await loop.run_in_executor(None, _cached_gemini_classify, cleaned_text)
        except Exception as e:
            print(f"ERROR Gemini Soft-Intent Fallback Error: {e}")
            job_data = None

        if not job_data:
            return {
                "error_response":      {"status": "error", "message": "Our AI service is temporarily unavailable. Please try again in a moment."},
                "local_category":      None,
                "local_confidence":    0.0,
                "language_type":       lang_type,
                "intent_type":         "none",
                "rejection_stage":     "gemini_error",
                "input_quality_reason": quality_reason,
                "adaptive_threshold":  None,
            }

        if job_data["status"] != "VALID":
            refusal = job_data.get("refusal_reason")
            if job_data["status"] == "INVALID":
                msg = refusal or "Your request doesn't appear to be a home repair or maintenance request. Please describe a specific problem like a leak, electrical fault, broken door, etc."
            else:
                msg = refusal or "Your request was unclear. Please describe the specific issue in more detail (e.g. 'My bathroom tap is not working' or 'AC is making loud noise')."
            return {
                "error_response":      {"status": job_data["status"], "message": msg},
                "local_category":      None,
                "local_confidence":    0.0,
                "gemini_category":     job_data.get("category"),
                "gemini_confidence":   job_data.get("confidence"),
                "language_type":       lang_type,
                "intent_type":         "none",
                "rejection_stage":     "gemini_invalid",
                "input_quality_reason": quality_reason,
                "adaptive_threshold":  None,
            }

        gemini_conf = job_data.get("confidence")
        _cat3 = job_data.get("category") or "خدمت"
        urdu_summary_soft = job_data.get("urdu_summary") or ""
        if not urdu_summary_soft:
            print(f"INFO urdu_summary null from classify (stage3) for '{_cat3}' — calling dedicated summary API.")
            urdu_summary_soft, _ = await _get_urdu_summary(cleaned_text, _cat3)
        return {
            "final_category":      job_data["category"],
            "final_confidence":    gemini_conf or 0.0,
            "urdu_summary":        urdu_summary_soft,
            "used_llm":            True,
            "source":              "gemini",
            "local_category":      None,
            "local_confidence":    0.0,
            "gemini_category":     job_data["category"],
            "gemini_confidence":   gemini_conf,
            "summary_fallback":    not bool(job_data.get("urdu_summary")),
            "language_type":       lang_type,
            "intent_type":         "gemini_resolved",
            "rejection_stage":     None,
            "input_quality_reason": quality_reason,
            "adaptive_threshold":  None,
        }

    # ── Stage 4: Local classification ────────────────────────────────────────
    local_result      = local_classify(cleaned_text, lang_type)
    local_category:   Optional[str] = local_result["category"]
    local_confidence: float         = local_result["confidence_score"]
    best_rule_score:  float         = local_result.get("best_rule_score", 0.0)

    word_count         = len(cleaned_text.split())
    adaptive_threshold = compute_adaptive_threshold(word_count, intent_type, best_rule_score, lang_type)

    # ── Stage 5: High-confidence local path ──────────────────────────────────
    if local_confidence >= adaptive_threshold and local_category:
        urdu_summary, used_fallback = await _get_urdu_summary(cleaned_text, local_category)
        return {
            "final_category":      local_category,
            "final_confidence":    local_confidence,
            "urdu_summary":        urdu_summary,
            "used_llm":            False,
            "source":              "local",
            "local_category":      local_category,
            "local_confidence":    local_confidence,
            "gemini_category":     None,
            "gemini_confidence":   None,
            "summary_fallback":    used_fallback,
            "language_type":       lang_type,
            "intent_type":         intent_type,
            "rejection_stage":     None,
            "input_quality_reason": quality_reason,
            "adaptive_threshold":  adaptive_threshold,
        }

    # ── Stage 6: Gemini fallback ──────────────────────────────────────────────
    loop = asyncio.get_event_loop()
    try:
        job_data = await loop.run_in_executor(None, _cached_gemini_classify, cleaned_text)
    except Exception as e:
        print(f"ERROR Gemini Executor Error: {e}")
        job_data = None

    if not job_data:
        return {
            "error_response":      {"status": "error", "message": "AI processing failed."},
            "local_category":      local_category,
            "local_confidence":    local_confidence,
            "language_type":       lang_type,
            "intent_type":         intent_type,
            "rejection_stage":     "gemini_error",
            "input_quality_reason": quality_reason,
            "adaptive_threshold":  adaptive_threshold,
        }

    if job_data["status"] != "VALID":
        return {
            "error_response":      {"status": job_data["status"], "message": job_data.get("refusal_reason")},
            "local_category":      local_category,
            "local_confidence":    local_confidence,
            "gemini_category":     job_data.get("category"),
            "gemini_confidence":   job_data.get("confidence"),
            "language_type":       lang_type,
            "intent_type":         intent_type,
            "rejection_stage":     "gemini_invalid",
            "input_quality_reason": quality_reason,
            "adaptive_threshold":  adaptive_threshold,
        }

    gemini_conf = job_data.get("confidence")
    _cat6 = job_data.get("category") or "خدمت"
    _raw_summary = job_data.get("urdu_summary") or ""
    _fallback_used = not bool(_raw_summary)
    if _fallback_used:
        print(f"INFO urdu_summary null from classify (stage6) for '{_cat6}' — calling dedicated summary API.")
        _raw_summary, _fallback_used = await _get_urdu_summary(cleaned_text, _cat6)
    return {
        "final_category":      job_data["category"],
        "final_confidence":    gemini_conf or local_confidence,
        "urdu_summary":        _raw_summary,
        "used_llm":            True,
        "source":              "gemini",
        "local_category":      local_category,
        "local_confidence":    local_confidence,
        "gemini_category":     job_data["category"],
        "gemini_confidence":   gemini_conf,
        "summary_fallback":    _fallback_used,
        "language_type":       lang_type,
        "intent_type":         intent_type,
        "rejection_stage":     None,
        "input_quality_reason": quality_reason,
        "adaptive_threshold":  adaptive_threshold,
    }

# ---------------------------------------------------------------------------
# Orchestrator — standard
# ---------------------------------------------------------------------------

async def handle_dispatch_pipeline(audio_file_path: str) -> dict:
    """
    Hybrid AI dispatch pipeline.

    Flow:
        Audio → Whisper STT (async, language-hinted) → Preprocess
             → Local Classifier
             ├─ confidence ≥ 0.75 → local category + lightweight Gemini summary (async)
             └─ confidence < 0.75 → full Gemini pipeline (async via executor)
             → Edge TTS → Analytics log (with calibration data) → Response
    """
    # 1. Transcribe — non-blocking, language-hinted (suggestion #9)
    tr = await transcribe_audio_file(audio_file_path)
    if not tr:
        return {"status": "error", "message": "Transcription failed."}

    # 2. Preprocess
    cleaned_text = preprocess_text(tr.text)

    # 3. Classify + route (suggestions #7 + #8)
    routing = await _run_routing(cleaned_text)

    if "error_response" in routing:
        _log({
            "input_text":              cleaned_text,
            "predicted_category":      routing.get("gemini_category") or routing.get("local_category"),
            "confidence_score":        routing.get("local_confidence"),
            "used_llm":                "gemini_category" in routing,
            "source":                  "gemini" if "gemini_category" in routing else "local",
            "timestamp":               datetime.now(timezone.utc).isoformat(),
            "final_selected_category": None,
            "local_category":          routing.get("local_category"),
            "local_confidence":        routing.get("local_confidence"),
            "gemini_category":         routing.get("gemini_category"),
            "gemini_confidence":       routing.get("gemini_confidence"),
            "summary_fallback":        False,
            "detected_language":       tr.language,
            "language_probability":    tr.language_probability,
            "language_type":           routing.get("language_type"),
            "intent_type":             routing.get("intent_type"),
            "rejection_stage":         routing.get("rejection_stage"),
            "input_quality_reason":    routing.get("input_quality_reason"),
            "adaptive_threshold":      routing.get("adaptive_threshold"),
        })
        return routing["error_response"]

    final_category   = routing["final_category"]
    final_confidence = routing["final_confidence"]
    urdu_summary     = routing["urdu_summary"]
    used_llm         = routing["used_llm"]
    source           = routing["source"]

    # 4. Generate Base64 Audio
    audio_b64 = await generate_audio_base64(urdu_summary)
    if not audio_b64:
        return {"status": "error", "message": "Failed to generate TTS audio."}

    # 5. Log — full calibration payload
    log_task = _log({
        "input_text":              cleaned_text,
        "predicted_category":      final_category,
        "confidence_score":        final_confidence,
        "used_llm":                used_llm,
        "source":                  source,
        "timestamp":               datetime.now(timezone.utc).isoformat(),
        "final_selected_category": final_category,
        "local_category":          routing["local_category"],
        "local_confidence":        routing["local_confidence"],
        "gemini_category":         routing["gemini_category"],
        "gemini_confidence":       routing["gemini_confidence"],
        "summary_fallback":        routing["summary_fallback"],
        "detected_language":       tr.language,
        "language_probability":    tr.language_probability,
        "language_type":           routing["language_type"],
        "intent_type":             routing["intent_type"],
        "rejection_stage":         routing["rejection_stage"],
        "input_quality_reason":    routing["input_quality_reason"],
        "adaptive_threshold":      routing["adaptive_threshold"],
    })

    # 6. Background validation — only for local-classified predictions
    if source == "local" and log_task is not None:
        async def _validate_after_log():
            prediction_id = await log_task
            if prediction_id:
                await _background_validate(
                    prediction_id, cleaned_text, final_category, final_confidence
                )
        asyncio.get_event_loop().create_task(_validate_after_log())

    return {
        "status":      "VALID",
        "category":    final_category,
        "urduSummary": urdu_summary,
        "audioBase64": audio_b64,
        "confidence":  round(final_confidence, 4),
        "usedLLM":     used_llm,
        "source":      source,
        "transcript":  cleaned_text,
    }


async def handle_dispatch_text(text: str) -> dict:
    """
    Text-only variant used by the Node API proxy for /api/ai/dispatch-text.

    Flow:
        Text -> preprocess -> local classifier/Gemini routing -> Edge TTS
             -> analytics log -> response
    """
    cleaned_text = preprocess_text(text)
    if not cleaned_text:
        return {"status": "INVALID", "message": "Text input is empty."}

    routing = await _run_routing(cleaned_text)
    if "error_response" in routing:
        _log({
            "input_text":              cleaned_text,
            "predicted_category":      routing.get("gemini_category") or routing.get("local_category"),
            "confidence_score":        routing.get("local_confidence"),
            "used_llm":                routing.get("gemini_category") is not None,
            "source":                  "gemini" if routing.get("gemini_category") is not None else "local",
            "timestamp":               datetime.now(timezone.utc).isoformat(),
            "final_selected_category": None,
            "local_category":          routing.get("local_category"),
            "local_confidence":        routing.get("local_confidence"),
            "gemini_category":         routing.get("gemini_category"),
            "gemini_confidence":       routing.get("gemini_confidence"),
            "summary_fallback":        False,
            "detected_language":       None,
            "language_probability":    None,
            "language_type":           routing.get("language_type"),
            "intent_type":             routing.get("intent_type"),
            "rejection_stage":         routing.get("rejection_stage"),
            "input_quality_reason":    routing.get("input_quality_reason"),
            "adaptive_threshold":      routing.get("adaptive_threshold"),
        })
        return routing["error_response"]

    final_category   = routing["final_category"]
    final_confidence = routing["final_confidence"]
    urdu_summary     = routing["urdu_summary"]
    used_llm         = routing["used_llm"]
    source           = routing["source"]

    audio_b64 = await generate_audio_base64(urdu_summary)
    if not audio_b64:
        return {"status": "error", "message": "Failed to generate TTS audio."}

    log_task = _log({
        "input_text":              cleaned_text,
        "predicted_category":      final_category,
        "confidence_score":        final_confidence,
        "used_llm":                used_llm,
        "source":                  source,
        "timestamp":               datetime.now(timezone.utc).isoformat(),
        "final_selected_category": final_category,
        "local_category":          routing["local_category"],
        "local_confidence":        routing["local_confidence"],
        "gemini_category":         routing["gemini_category"],
        "gemini_confidence":       routing["gemini_confidence"],
        "summary_fallback":        routing["summary_fallback"],
        "detected_language":       None,
        "language_probability":    None,
        "language_type":           routing["language_type"],
        "intent_type":             routing["intent_type"],
        "rejection_stage":         routing["rejection_stage"],
        "input_quality_reason":    routing["input_quality_reason"],
        "adaptive_threshold":      routing["adaptive_threshold"],
    })

    if source == "local" and log_task is not None:
        async def _validate_after_log_text():
            prediction_id = await log_task
            if prediction_id:
                await _background_validate(
                    prediction_id, cleaned_text, final_category, final_confidence
                )
        asyncio.get_event_loop().create_task(_validate_after_log_text())

    return {
        "status":      "VALID",
        "category":    final_category,
        "urduSummary": urdu_summary,
        "audioBase64": audio_b64,
        "confidence":  round(final_confidence, 4),
        "usedLLM":     used_llm,
        "source":      source,
        "transcript":  cleaned_text,
    }

# ---------------------------------------------------------------------------
# Orchestrator — streaming variant
# ---------------------------------------------------------------------------

async def handle_dispatch_pipeline_stream(audio_file_path: str) -> AsyncIterator[str]:
    """
    Streaming variant — yields SSE frames.

    Events: meta → audio (×N) → done   |   error (on failure)
    meta fires immediately after classification; audio streams while TTS generates.
    """
    # 1. Transcribe
    tr = await transcribe_audio_file(audio_file_path)
    if not tr:
        yield _make_sse("error", {"message": "Transcription failed."})
        return

    # 2. Preprocess
    cleaned_text = preprocess_text(tr.text)

    # 3. Classify + route
    routing = await _run_routing(cleaned_text)
    if "error_response" in routing:
        err = routing["error_response"]
        _log({
            "input_text":              cleaned_text,
            "predicted_category":      routing.get("gemini_category") or routing.get("local_category"),
            "confidence_score":        routing.get("local_confidence"),
            "used_llm":                "gemini_category" in routing,
            "source":                  "gemini" if "gemini_category" in routing else "local",
            "timestamp":               datetime.now(timezone.utc).isoformat(),
            "final_selected_category": None,
            "local_category":          routing.get("local_category"),
            "local_confidence":        routing.get("local_confidence"),
            "gemini_category":         routing.get("gemini_category"),
            "gemini_confidence":       routing.get("gemini_confidence"),
            "summary_fallback":        False,
            "detected_language":       tr.language,
            "language_probability":    tr.language_probability,
            "language_type":           routing.get("language_type"),
            "intent_type":             routing.get("intent_type"),
            "rejection_stage":         routing.get("rejection_stage"),
            "input_quality_reason":    routing.get("input_quality_reason"),
            "adaptive_threshold":      routing.get("adaptive_threshold"),
        })
        yield _make_sse("error", {"status": err.get("status", "error"), "message": err.get("message")})
        return

    final_category   = routing["final_category"]
    final_confidence = routing["final_confidence"]
    urdu_summary     = routing["urdu_summary"]
    used_llm         = routing["used_llm"]
    source           = routing["source"]

    # 4. Emit metadata immediately — client shows category before audio arrives
    yield _make_sse("meta", {
        "status":     "VALID",
        "category":   final_category,
        "confidence": round(final_confidence, 4),
        "usedLLM":    used_llm,
        "source":     source,
        "transcript": cleaned_text,
    })

    # 5. Stream TTS audio
    try:
        async for chunk_bytes in generate_audio_stream(urdu_summary):
            yield _make_sse("audio", base64.b64encode(chunk_bytes).decode("utf-8"))
    except Exception as e:
        print(f"ERROR TTS Stream Error: {e}")
        yield _make_sse("error", {"message": "TTS streaming failed."})
        return

    # 6. Log + background validate
    log_task = _log({
        "input_text":              cleaned_text,
        "predicted_category":      final_category,
        "confidence_score":        final_confidence,
        "used_llm":                used_llm,
        "source":                  source,
        "timestamp":               datetime.now(timezone.utc).isoformat(),
        "final_selected_category": final_category,
        "local_category":          routing["local_category"],
        "local_confidence":        routing["local_confidence"],
        "gemini_category":         routing["gemini_category"],
        "gemini_confidence":       routing["gemini_confidence"],
        "summary_fallback":        routing["summary_fallback"],
        "detected_language":       tr.language,
        "language_probability":    tr.language_probability,
        "language_type":           routing["language_type"],
        "intent_type":             routing["intent_type"],
        "rejection_stage":         routing["rejection_stage"],
        "input_quality_reason":    routing["input_quality_reason"],
        "adaptive_threshold":      routing["adaptive_threshold"],
    })

    if source == "local" and log_task is not None:
        async def _validate_after_log_stream():
            prediction_id = await log_task
            if prediction_id:
                await _background_validate(
                    prediction_id, cleaned_text, final_category, final_confidence
                )
        asyncio.get_event_loop().create_task(_validate_after_log_stream())

    yield _make_sse("done", {})
