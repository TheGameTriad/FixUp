import re
from typing import Literal

import numpy as np
from sentence_transformers import SentenceTransformer

# ---------------------------------------------------------------------------
# Adaptive threshold base — tuned at startup from calibration data
# ---------------------------------------------------------------------------
_THRESHOLD_BASE: float = 0.62


def set_threshold_base(value: float) -> None:
    """Override the base routing threshold (clamped 0.50–0.82). Called on startup."""
    global _THRESHOLD_BASE
    _THRESHOLD_BASE = round(max(0.50, min(0.82, value)), 4)
    print(f"Classifier threshold base updated to {_THRESHOLD_BASE}")


# ---------------------------------------------------------------------------
# Category definitions — 15 examples each: [0:5] English, [5:10] Roman Urdu, [10:15] Urdu script
# ---------------------------------------------------------------------------
CATEGORIES: dict[str, list[str]] = {
    "Plumber": [
        # English
        "water is leaking from the pipe under my sink",
        "the toilet is blocked and overflowing everywhere",
        "please fix the water tap in my bathroom",
        "pipe burst in the kitchen, water everywhere",
        "the bathroom drain is clogged and not clearing",
        # Roman Urdu
        "mera kitchen ka pipe leak kar raha hai",
        "paani nahi aa raha bathroom mein",
        "nalka band ho gaya hai paani nahi aata",
        "mere ghar mein paani ka nalka kharab hai",
        "bathroom ka drain jam ho gaya hai",
        # Urdu script
        "کچن کا پائپ لیک کر رہا ہے",
        "باتھ روم میں پانی نہیں آ رہا",
        "نلکا بند ہو گیا ہے",
        "پائپ ٹوٹ گئی ہے پانی گر رہا ہے",
        "ناکارہ ٹونٹی ٹھیک کرنی ہے",
    ],
    "Electrician": [
        # English
        "the light switch in my room is not working",
        "my ceiling fan stopped spinning completely",
        "the electrical wiring needs to be fixed or replaced",
        "the power socket near my bed is broken",
        "the circuit breaker keeps tripping every hour",
        # Roman Urdu
        "light nahi jal rahi hai kamray mein",
        "fan kharab hai bilkul nahi chalta",
        "bijli ka masla hai switch kaam nahi karta",
        "socket se spark aa raha hai",
        "wiring lagwani hai ghar mein nai",
        # Urdu script
        "لائٹ نہیں جل رہی",
        "پنکھا خراب ہے بالکل نہیں چلتا",
        "بجلی کا مسئلہ ہے سوئچ کام نہیں کرتا",
        "سوکٹ سے چنگاری آ رہی ہے",
        "وائرنگ لگوانی ہے گھر میں",
    ],
    "Carpenter": [
        # English
        "my door hinge is broken and the door will not close",
        "the wooden kitchen cabinet door fell off",
        "the window frame is cracked and needs repair",
        "I need help assembling my new furniture set",
        "the wooden floor boards are squeaking loudly",
        # Roman Urdu
        "darwaza nahi band hota qabza toot gaya",
        "almari ka darwaza gir gaya hai",
        "darwaza banwana hai naya ghar ka",
        "furniture assemble karwana hai",
        "khidki ki frame toot gayi hai",
        # Urdu script
        "دروازہ نہیں بند ہوتا قبضہ ٹوٹ گیا",
        "الماری کا دروازہ گر گیا ہے",
        "دروازہ بنوانا ہے نیا",
        "فرنیچر لگوانا ہے",
        "کھڑکی کا فریم ٹوٹ گیا ہے",
    ],
    "Painter": [
        # English
        "my bedroom walls need a fresh coat of paint",
        "the paint on my ceiling is peeling and flaking off",
        "I want the whole room repainted in a new color",
        "the exterior wall paint is fading and peeling",
        "I need someone to polish and finish the wooden surface",
        # Roman Urdu
        "deewar paint karwani hai kamray ki",
        "ceiling ka paint utar raha hai",
        "kamra naya rang karwana hai",
        "bahar ki deewar ka rang kharab ho gaya",
        "lakdi ko polish karwana hai",
        # Urdu script
        "دیوار پینٹ کروانی ہے کمرے کی",
        "چھت کا رنگ اتر رہا ہے",
        "کمرہ نیا رنگ کروانا ہے",
        "باہر کی دیوار کا رنگ خراب ہو گیا",
        "لکڑی کو پالش کروانا ہے",
    ],
    "AC Technician": [
        # English
        "my air conditioner is not cooling the room at all",
        "the split AC unit is making a loud rattling noise",
        "the AC needs its annual service and filter cleaning",
        "I think the AC needs a gas refill as it lost cooling",
        "the AC remote is not working and does not respond",
        # Roman Urdu
        "ac thanda nahi kar raha bilkul",
        "ac se awaz aa rahi hai zor ki",
        "ac ka service karwana hai saal ka",
        "ac mein gas khatam ho gayi cooling nahi",
        "ac remote kaam nahi kar raha",
        # Urdu script
        "اے سی ٹھنڈا نہیں کر رہا بالکل",
        "اے سی سے آواز آ رہی ہے",
        "اے سی سروس کروانی ہے",
        "اے سی میں گیس ختم ہو گئی کولنگ نہیں",
        "اے سی ریموٹ کام نہیں کر رہا",
    ],
}

# ---------------------------------------------------------------------------
# Language-specific keyword boosts — never mix languages during matching
# ---------------------------------------------------------------------------
# Tiered keyword boosts — tier1=category-unique (weight 1.0), tier2=useful but shared (0.5), tier3=noise (0.2)
# _rule_score reads these tiers and applies weights + negation penalty automatically.
KEYWORD_BOOSTS: dict[str, dict[str, dict[str, list[str]]]] = {
    "Plumber": {
        "english": {
            "tier1": ["leak", "pipe", "tap", "drain", "toilet", "flush", "sewage", "valve", "plumbing", "clog", "blockage"],
            "tier2": ["water"],
            "tier3": ["fix", "broken", "issue"],
        },
        "roman": {
            "tier1": ["nalka", "nalki", "pipe", "paipa", "tapkna", "drain", "toilet"],
            "tier2": ["paani", "pani", "leak", "bund"],
            "tier3": ["kharab", "masla"],
        },
        "urdu": {
            "tier1": ["پائپ", "نلکا", "لیک", "ڈرین", "ٹوائلٹ", "نکاسی", "والو", "ٹونٹی"],
            "tier2": ["پانی"],
            "tier3": ["خراب", "مسئلہ"],
        },
    },
    "Electrician": {
        "english": {
            "tier1": ["wiring", "socket", "circuit", "voltage", "fuse", "electrician", "electricity", "spark"],
            "tier2": ["fan", "switch", "bulb", "light", "electric", "power"],
            "tier3": ["fix", "broken", "issue"],
        },
        "roman": {
            "tier1": ["wiring", "socket", "fuse", "spark", "voltage", "bijlee"],
            "tier2": ["fan", "switch", "bijli", "bulb", "light"],
            "tier3": ["kharab", "masla"],
        },
        "urdu": {
            "tier1": ["وائرنگ", "سوکٹ", "فیوز", "چنگاری", "بجلی"],
            "tier2": ["پنکھا", "سوئچ", "بلب", "لائٹ"],
            "tier3": ["خراب", "مسئلہ"],
        },
    },
    "Carpenter": {
        "english": {
            "tier1": ["hinge", "cabinet", "wardrobe", "drawer", "carpenter", "woodwork"],
            "tier2": ["door", "window", "wood", "furniture", "shelf", "frame"],
            "tier3": ["fix", "broken", "repair"],
        },
        "roman": {
            "tier1": ["qabza", "almari", "carpenter", "lakdi"],
            "tier2": ["darwaza", "darvaza", "khidki", "furniture", "shelf", "frame"],
            "tier3": ["kharab", "toot"],
        },
        "urdu": {
            "tier1": ["قبضہ", "الماری", "لکڑی", "فریم"],
            "tier2": ["دروازہ", "کھڑکی", "فرنیچر", "شیلف"],
            "tier3": ["خراب", "ٹوٹ"],
        },
    },
    "Painter": {
        "english": {
            "tier1": ["paint", "primer", "stain", "painting", "polish"],
            "tier2": ["wall", "ceiling", "color", "brush", "coat"],
            "tier3": ["fix", "repair"],
        },
        "roman": {
            "tier1": ["paint", "primer", "polish"],
            "tier2": ["deewar", "ceiling", "rang", "rung", "brush", "coat"],
            "tier3": ["kharab"],
        },
        "urdu": {
            "tier1": ["پینٹ", "پرائمر", "پالش"],
            "tier2": ["دیوار", "چھت", "رنگ", "برش"],
            "tier3": ["خراب"],
        },
    },
    "AC Technician": {
        "english": {
            "tier1": ["ac", "air conditioner", "compressor", "hvac", "airconditioner", "refrigerant"],
            "tier2": ["cooling", "gas", "remote", "filter", "service"],
            "tier3": ["fix", "broken", "noise"],
        },
        "roman": {
            "tier1": ["ac", "compressor"],
            "tier2": ["cooling", "gas", "remote", "filter", "thanda", "service"],
            "tier3": ["kharab", "awaz"],
        },
        "urdu": {
            "tier1": ["اے سی", "کمپریسر"],
            "tier2": ["کولنگ", "گیس", "ریموٹ", "فلٹر", "ٹھنڈا"],
            "tier3": ["خراب", "آواز"],
        },
    },
}

# ---------------------------------------------------------------------------
# Intent keyword sets
# ---------------------------------------------------------------------------
_REPAIR_KEYWORDS: dict[str, frozenset] = {
    "english": frozenset({
        "broken", "leaking", "not working", "damaged", "cracked", "blocked",
        "clogged", "faulty", "fix", "repair", "issue", "problem", "stopped",
        "dead", "malfunction", "fault", "burst",
    }),
    "roman": frozenset({
        "kharab", "kharap", "masla", "problem", "leak", "toot", "band",
        "nahi", "fix", "repair", "jam", "broken", "damage", "gaya", "gayi",
        "chalti", "chalta", "tapak", "awaaz", "awaz", "shor", "zyada",
        "kharaab", "kaam", "nahi",
    }),
    "urdu": frozenset({
        "خراب", "مسئلہ", "لیک", "ٹوٹ", "بند", "نہیں", "ٹپک",
        "ٹوٹا", "جام", "مرمت", "خرابی",
    }),
}

_CONSTRUCTION_KEYWORDS: dict[str, frozenset] = {
    "english": frozenset({
        "install", "build", "make", "construct", "assemble",
        "set up", "mount", "hang", "put in", "need",
    }),
    "roman": frozenset({
        "banana", "banwana", "banao", "install", "lagwana", "lagao",
        "karwana", "chahiye", "chahye", "banaiye", "lagaiye", "dalwana",
        "banwa", "laga", "lagwa",
    }),
    "urdu": frozenset({
        "بنانا", "بنوانا", "لگوانا", "انسٹال", "بنائیں",
        "لگائیں", "چاہیے", "ڈالوانا",
    }),
}

_NEGATION_WORDS: dict[str, frozenset] = {
    "english": frozenset({"not", "no", "never", "don't", "doesn't", "won't", "can't", "without"}),
    "roman":   frozenset({"nahi", "nahin", "na", "mat", "nay", "bilkul nahi", "nahi chahiye"}),
    "urdu":    frozenset({"نہیں", "نہ", "مت", "بغیر", "کبھی نہیں"}),
}

_INVALID_REGEXES: list[re.Pattern] = [
    re.compile(r'\bjab\s+baarish\b', re.IGNORECASE),
    re.compile(r'\bwhen\s+it\s+rains\b', re.IGNORECASE),
    re.compile(r'^(hello|hi|hey|salam|assalam|السلام)', re.IGNORECASE),
    re.compile(r'\bjust\s+(calling|checking)\b', re.IGNORECASE),
    re.compile(r'\bkaise\s+ho\b', re.IGNORECASE),
    re.compile(r'\bkya\s+haal\b', re.IGNORECASE),
]

# Stop words for quality check
_STOP_WORDS: frozenset = frozenset({
    "the", "a", "an", "is", "in", "and", "or", "my", "i", "me", "to",
    "of", "it", "that", "this", "at", "on", "for", "with", "by",
    "hai", "ka", "ki", "ko", "se", "mein", "aur", "bhi", "yeh", "woh",
    "mera", "meri", "mere", "ap", "aap", "hain", "tha", "thi", "par",
})

# Roman Urdu markers for language detection
_ROMAN_URDU_MARKERS: frozenset = frozenset({
    "hai", "hain", "ka", "ki", "ko", "se", "mein", "par", "nahi", "nahin",
    "mera", "meri", "mere", "karo", "karna", "toot", "kharab", "kharap",
    "paani", "pani", "nalka", "bijli", "bijlee", "darwaza", "darvaza",
    "gaya", "gayi", "raha", "rahi", "aur", "wala", "wali",
    "banana", "banwana", "lagwana", "karwana", "chahiye", "masla",
    "thanda", "khatam", "band", "jam", "chalti", "chalta",
})

# ---------------------------------------------------------------------------
# Lazy-loaded singletons
# ---------------------------------------------------------------------------
_MODEL: SentenceTransformer | None = None
# Nested: category → lang → mean embedding vector
_CATEGORY_EMBEDDINGS: dict[str, dict[str, np.ndarray]] | None = None


def _get_model() -> SentenceTransformer:
    global _MODEL
    if _MODEL is None:
        # paraphrase-multilingual-MiniLM-L12-v2 explicitly trained on 50+ languages
        # including Urdu — produces significantly higher cosine similarities for
        # Roman Urdu and Urdu script than the English-only all-MiniLM-L6-v2.
        print("Loading Sentence Transformer (paraphrase-multilingual-MiniLM-L12-v2)...")
        _MODEL = SentenceTransformer("paraphrase-multilingual-MiniLM-L12-v2")
        print("Sentence Transformer loaded.")
    return _MODEL


def _get_category_embeddings() -> dict[str, dict[str, np.ndarray]]:
    """
    Language-stratified mean embeddings per category.
    Each category stores separate centroids for english/roman/urdu plus a combined 'all'.
    Using language-matched centroids improves cosine sim accuracy vs a single blended centroid.
    """
    global _CATEGORY_EMBEDDINGS
    if _CATEGORY_EMBEDDINGS is None:
        model = _get_model()
        _CATEGORY_EMBEDDINGS = {}
        for cat, examples in CATEGORIES.items():
            eng_emb   = np.mean(model.encode(examples[0:5],  convert_to_numpy=True), axis=0)
            roman_emb = np.mean(model.encode(examples[5:10], convert_to_numpy=True), axis=0)
            urdu_emb  = np.mean(model.encode(examples[10:15],convert_to_numpy=True), axis=0)
            all_emb   = np.mean(model.encode(examples,       convert_to_numpy=True), axis=0)
            _CATEGORY_EMBEDDINGS[cat] = {
                "english": eng_emb,
                "roman":   roman_emb,
                "urdu":    urdu_emb,
                "all":     all_emb,
            }
    return _CATEGORY_EMBEDDINGS


# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------

def _cosine_sim(a: np.ndarray, b: np.ndarray) -> float:
    denom = np.linalg.norm(a) * np.linalg.norm(b)
    return float(np.dot(a, b) / denom) if denom > 1e-8 else 0.0


_TIER_WEIGHTS = {"tier1": 1.0, "tier2": 0.5, "tier3": 0.2}


def _rule_score(text: str, category: str, lang_type: str) -> float:
    """
    Tiered keyword score, clamped [0, 1]. Saturates at 3 equivalent tier-1 hits.

    Tier weights: tier1=1.0 (category-unique), tier2=0.5 (useful but shared), tier3=0.2 (noise).
    Negation penalty: keyword preceded within 2 tokens by a negation word scores -0.5 × tier_weight
    instead of +weight, preventing "bijli nahi chahiye" from boosting Electrician.
    """
    text_lower = text.lower()
    words      = text_lower.split()
    lang_boosts = KEYWORD_BOOSTS.get(category, {}).get(lang_type, {})
    negations   = _NEGATION_WORDS.get(lang_type, _NEGATION_WORDS["english"])

    # Build (keyword, weight) pairs — support both tiered dicts and legacy flat lists
    kw_weights: list[tuple[str, float]] = []
    if isinstance(lang_boosts, dict):
        for tier, kws in lang_boosts.items():
            w = _TIER_WEIGHTS.get(tier, 0.5)
            for kw in kws:
                kw_weights.append((kw, w))
    else:
        for kw in lang_boosts:
            kw_weights.append((kw, 1.0))

    score = 0.0
    for kw, weight in kw_weights:
        if kw not in text_lower:
            continue
        kw_tokens = kw.split()
        for i in range(len(words) - len(kw_tokens) + 1):
            if words[i:i + len(kw_tokens)] == kw_tokens:
                window = words[max(0, i - 2):i]
                if any(neg in window for neg in negations):
                    score -= weight * 0.5
                else:
                    score += weight
                break

    return float(max(0.0, min(score / 3.0, 1.0)))


# ---------------------------------------------------------------------------
# Public API — language detection
# ---------------------------------------------------------------------------

def detect_language_type(text: str) -> Literal["urdu", "roman", "english"]:
    """Detect whether text is Urdu script, Roman Urdu, or English."""
    urdu_chars = sum(1 for c in text if '؀' <= c <= 'ۿ')
    if urdu_chars >= 2:
        return "urdu"
    words = {w.lower() for w in text.split()}
    if words & _ROMAN_URDU_MARKERS:
        return "roman"
    return "english"


# ---------------------------------------------------------------------------
# Public API — input quality check
# ---------------------------------------------------------------------------

def check_input_quality(text: str) -> tuple[bool, str]:
    """
    Gate 1: Reject inputs that are too short or lack meaningful content.
    Returns (is_valid, reason) where reason is 'ok' | 'too_short' | 'insufficient_content'.
    """
    words = text.split()
    if len(words) < 3:
        return False, "too_short"
    meaningful = [w for w in words if w.lower() not in _STOP_WORDS]
    if len(meaningful) < 2:
        return False, "insufficient_content"
    return True, "ok"


# ---------------------------------------------------------------------------
# Public API — intent validation
# ---------------------------------------------------------------------------

def validate_intent(text: str, lang_type: str = "english") -> tuple[bool, str]:
    """
    Gate 2: Detect repair or construction intent. Rejects observations/greetings.
    Returns (has_intent, intent_type) where intent_type is 'repair'|'construction'|'none'.

    Strategy:
      1. Hard-reject known invalid patterns (greetings, weather observations).
      2. Check primary-language keyword set first (faster, more accurate).
      3. Fall back to all languages to handle code-switching (common in Pakistani speech).
      4. Check multi-word English phrases that keyword splitting misses.
    """
    for pat in _INVALID_REGEXES:
        if pat.search(text):
            return False, "none"

    text_lower = text.lower()
    words = set(text_lower.split())

    # Primary language check
    repair_kws       = _REPAIR_KEYWORDS.get(lang_type, _REPAIR_KEYWORDS["english"])
    construction_kws = _CONSTRUCTION_KEYWORDS.get(lang_type, _CONSTRUCTION_KEYWORDS["english"])

    if words & repair_kws:
        return True, "repair"
    if words & construction_kws:
        return True, "construction"

    # Multi-word English patterns missed by token split
    if any(phrase in text_lower for phrase in (
        "not working", "doesn't work", "wont work", "won't work",
        "stopped working", "no cooling", "not cooling",
    )):
        return True, "repair"

    # Cross-language fallback — code-switching is common
    for lang, kws in _REPAIR_KEYWORDS.items():
        if lang != lang_type and (words & kws):
            return True, "repair"
    for lang, kws in _CONSTRUCTION_KEYWORDS.items():
        if lang != lang_type and (words & kws):
            return True, "construction"

    return False, "none"


# ---------------------------------------------------------------------------
# Public API — adaptive confidence threshold
# ---------------------------------------------------------------------------

def compute_adaptive_threshold(
    word_count: int,
    intent_type: str,
    best_rule_score: float,
    lang_type: str,
) -> float:
    """
    Dynamic routing threshold — replaces hardcoded 0.75.

    Base starts at 0.62 (lower than old 0.75) because quality + intent gates
    already filter garbage — inputs reaching here are higher signal.

    Raises threshold when:
      - Input is short (embeddings less reliable on short text)
      - Input is Urdu script (sentence-transformer was trained on English/multilingual,
        Urdu script produces weaker similarity scores)

    Lowers threshold when:
      - Strong keyword signal (trust local classifier)
      - Clear actionable intent (repair or construction confirmed)
    """
    threshold = _THRESHOLD_BASE

    if word_count <= 4:
        threshold += 0.10
    elif word_count <= 6:
        threshold += 0.04

    if lang_type == "urdu":
        threshold += 0.04

    if best_rule_score >= 0.67:    # ≥ 2 keyword hits
        threshold -= 0.08
    elif best_rule_score >= 0.33:  # 1 keyword hit
        threshold -= 0.03

    if intent_type in ("repair", "construction"):
        threshold -= 0.05

    return round(max(0.50, min(0.82, threshold)), 4)


# ---------------------------------------------------------------------------
# Public API — classifier
# ---------------------------------------------------------------------------

def warm_up() -> None:
    """
    Eagerly loads the sentence transformer and pre-computes all category embeddings.
    Call once at server startup to eliminate cold-start latency on the first request.
    Without this, the first classify call blocks for 5-15s while the model downloads/loads.
    """
    try:
        _get_category_embeddings()
        print("Local classifier warmed up.")
    except Exception as e:
        print(f"WARNING Classifier Warm-up Failed: {e}")


def local_classify(text: str, lang_type: str | None = None) -> dict:
    """
    Hybrid local classifier.
    Score = (embedding_cosine_sim × 0.7) + (keyword_rule_score × 0.3), clamped [0, 1].

    Uses language-matched category centroid for more accurate cosine similarity.

    Returns:
        {
          "category": str | None,
          "confidence_score": float,
          "best_rule_score": float,   ← used by compute_adaptive_threshold
          "lang_type": str,
        }
    """
    resolved_lang = lang_type or detect_language_type(text)

    if not text or len(text.split()) < 2:
        return {"category": None, "confidence_score": 0.0,
                "best_rule_score": 0.0, "lang_type": resolved_lang}

    try:
        model          = _get_model()
        cat_embeddings = _get_category_embeddings()
        text_emb       = model.encode([text], convert_to_numpy=True)[0]

        scores:      dict[str, float] = {}
        rule_scores: dict[str, float] = {}
        for cat, lang_embs in cat_embeddings.items():
            cat_emb   = lang_embs.get(resolved_lang, lang_embs["all"])
            emb_score = _cosine_sim(text_emb, cat_emb)
            rule      = _rule_score(text, cat, resolved_lang)
            rule_scores[cat] = rule
            scores[cat]      = max(0.0, min(1.0, (emb_score * 0.7) + (rule * 0.3)))

        best = max(scores, key=scores.get)
        return {
            "category":         best,
            "confidence_score": round(scores[best], 4),
            "best_rule_score":  round(rule_scores[best], 4),
            "lang_type":        resolved_lang,
        }

    except Exception as e:
        print(f"WARNING Local Classifier Error: {e}")
        return {"category": None, "confidence_score": 0.0,
                "best_rule_score": 0.0, "lang_type": resolved_lang}


def get_example_counts() -> dict[str, int]:
    """Returns number of training examples per category (static + any production additions)."""
    return {cat: len(exs) for cat, exs in CATEGORIES.items()}


def retrain_from_examples(new_examples: dict[str, list[str]]) -> dict:
    """
    Merge production examples into CATEGORIES and reset the embedding cache.

    new_examples: {category: [text, ...]} — as returned by analytics.get_retrain_examples().
    Only known categories are accepted. Unknown keys are skipped.
    Duplicate texts are de-duplicated. Embeddings are recomputed on next classify call
    (or immediately via warm_up()).

    Returns a summary: {category: {"before": int, "added": int, "after": int}}.
    """
    global _CATEGORY_EMBEDDINGS
    summary: dict[str, dict] = {}
    added_any = False

    for cat, texts in new_examples.items():
        if cat not in CATEGORIES:
            print(f"WARNING retrain_from_examples: unknown category '{cat}' skipped.")
            continue
        before = len(CATEGORIES[cat])
        existing_set = set(CATEGORIES[cat])
        added = 0
        for t in texts:
            t = t.strip()
            if t and t not in existing_set:
                CATEGORIES[cat].append(t)
                existing_set.add(t)
                added += 1
        summary[cat] = {"before": before, "added": added, "after": len(CATEGORIES[cat])}
        if added:
            added_any = True

    if added_any:
        _CATEGORY_EMBEDDINGS = None  # force recompute on next classify call
        print(f"Classifier retrained. Embedding cache cleared. Summary: {summary}")

    return summary
