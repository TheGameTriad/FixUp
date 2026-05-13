import asyncio
import os
import shutil
import uuid
from contextlib import asynccontextmanager
from typing import Optional

from fastapi import FastAPI, Request, UploadFile, File, HTTPException
from fastapi.middleware.cors import CORSMiddleware
from fastapi.responses import JSONResponse, StreamingResponse
from pydantic import BaseModel
from slowapi import Limiter, _rate_limit_exceeded_handler
from slowapi.errors import RateLimitExceeded
from slowapi.util import get_remote_address

from analytics import (
    init_db, get_stats, get_calibration_stats,
    submit_feedback, get_feedback_summary,
    load_calibrated_threshold, get_retrain_examples,
    get_review_queue, resolve_review_item,
)
from classifier import warm_up as classifier_warm_up, set_threshold_base, retrain_from_examples, get_example_counts
from llm_service import (
    handle_dispatch_pipeline,
    handle_dispatch_pipeline_stream,
    handle_dispatch_text,
    is_ready,
)
from rag import chat as rag_chat

# ---------------------------------------------------------------------------
# Rate limiter
# ---------------------------------------------------------------------------
limiter = Limiter(key_func=get_remote_address)

# ---------------------------------------------------------------------------
# Startup / shutdown
# ---------------------------------------------------------------------------

@asynccontextmanager
async def lifespan(app: FastAPI):
    init_db()
    print("Analytics DB initialized.")
    # Auto-tune threshold from historical calibration data (requires >= 50 Gemini-routed rows).
    calibrated = load_calibrated_threshold(min_sample=50)
    if calibrated is not None:
        set_threshold_base(calibrated)
    # Warm up classifier — loads sentence transformer and pre-computes category embeddings.
    loop = asyncio.get_event_loop()
    await loop.run_in_executor(None, classifier_warm_up)
    yield

# ---------------------------------------------------------------------------
# App
# ---------------------------------------------------------------------------
app = FastAPI(
    title="FixUp Audio Dispatch API",
    description="Hybrid AI pipeline: Whisper → Local Classifier → Gemini → EdgeTTS.",
    lifespan=lifespan,
)
app.state.limiter = limiter
app.add_exception_handler(RateLimitExceeded, _rate_limit_exceeded_handler)

# ---------------------------------------------------------------------------
# CORS
# ---------------------------------------------------------------------------
app.add_middleware(
    CORSMiddleware,
    allow_origins=[
        "http://localhost:8080",
        "http://127.0.0.1:8080",
        "http://192.168.10.3:8080",
        "http://localhost:3000",
        "http://localhost:3001",
        "http://127.0.0.1:3000",
        "http://127.0.0.1:3001",
    ],
    allow_credentials=True,
    allow_methods=["*"],
    allow_headers=["*"],
)

# ---------------------------------------------------------------------------
# Validation constants
# ---------------------------------------------------------------------------
MAX_FILE_SIZE_BYTES = 10 * 1024 * 1024   # 10 MB

ALLOWED_AUDIO_TYPES = {
    "audio/mpeg", "audio/mp4", "audio/wav", "audio/x-wav",
    "audio/ogg", "audio/webm", "audio/flac", "audio/m4a",
    "audio/x-m4a", "audio/aac", "audio/3gpp", "audio/3gpp2",
    # browsers sometimes send these for recorded blobs
    "audio/webm;codecs=opus", "application/octet-stream",
}


async def _validate_and_save(file: UploadFile) -> str:
    """
    Validates MIME type and file size, saves to a temp path, and returns that path.
    Raises HTTPException on any validation failure.
    """
    # MIME type check
    content_type = (file.content_type or "").split(";")[0].strip().lower()
    if content_type and content_type not in ALLOWED_AUDIO_TYPES:
        raise HTTPException(
            status_code=415,
            detail=f"Unsupported media type '{content_type}'. Send an audio file.",
        )

    # Read into memory to check size before writing to disk
    content = await file.read()
    if len(content) > MAX_FILE_SIZE_BYTES:
        raise HTTPException(
            status_code=413,
            detail=f"File too large. Maximum allowed size is {MAX_FILE_SIZE_BYTES // (1024*1024)} MB.",
        )
    if len(content) == 0:
        raise HTTPException(status_code=400, detail="Uploaded file is empty.")

    # Save to temp path
    temp_path = f"temp_{uuid.uuid4().hex}_{file.filename or 'audio'}"
    try:
        with open(temp_path, "wb") as f:
            f.write(content)
    except Exception as e:
        raise HTTPException(status_code=500, detail=f"Failed to save upload: {e}")

    return temp_path


def _cleanup(path: str) -> None:
    if path and os.path.exists(path):
        os.remove(path)


class TextDispatchPayload(BaseModel):
    text: str


class ChatPayload(BaseModel):
    query: str
    role:  str = "client"


class FeedbackPayload(BaseModel):
    prediction_id:    int
    correct_category: str


class ReviewResolvePayload(BaseModel):
    confirmed_category: Optional[str] = None
    dismiss:            bool          = False

# ---------------------------------------------------------------------------
# Endpoints
# ---------------------------------------------------------------------------

@app.get("/")
def read_root():
    if os.getenv("OPENROUTER_API_KEY"):
        return {"status": "ok", "service": "FixUp Audio Pipeline", "message": "Ready."}
    raise HTTPException(status_code=500, detail="OPENROUTER_API_KEY is NOT loaded.")


@app.get("/ready")
def ready_check():
    """
    Liveness + readiness check.
    Returns 200 only when all AI models are fully loaded.
    Use this before sending traffic — avoids silent failures during cold start.
    """
    if is_ready():
        return {"status": "ready"}
    raise HTTPException(status_code=503, detail="Models are still loading. Retry in a few seconds.")


@app.get("/admin/stats")
def admin_stats():
    """Analytics summary for the admin dashboard."""
    stats = get_stats()
    if "error" in stats:
        raise HTTPException(status_code=500, detail=stats["error"])
    return stats


@app.get("/admin/calibration")
def admin_calibration():
    """
    Suggestion #7 — confidence calibration data.

    Compares local classifier vs Gemini decisions on every request where
    Gemini was called (low-confidence path). Use this to tune CONFIDENCE_THRESHOLD:

      - If suggested_threshold < current (0.75): local classifier agrees with Gemini
        at lower scores than expected → safe to lower threshold, reduce LLM usage.
      - If suggested_threshold > current (0.75): local classifier disagrees with Gemini
        in the 0.70-0.75 band → raise threshold or add more training examples.

    Needs at least a few Gemini-routed requests before data appears.
    """
    data = get_calibration_stats()
    if "error" in data:
        raise HTTPException(status_code=500, detail=data["error"])
    return data


@app.post("/feedback")
def feedback(payload: FeedbackPayload):
    """
    Record a human correction for a prediction.
    Body: { prediction_id: int, correct_category: str }
    Stores user_correction in the analytics DB — used by /admin/retrain
    to build high-quality supervised training examples.
    """
    result = submit_feedback(payload.prediction_id, payload.correct_category)
    if "error" in result:
        raise HTTPException(status_code=400, detail=result["error"])
    return result


@app.get("/admin/feedback")
def admin_feedback():
    """Summary of human corrections: agreement rate and per-category breakdown."""
    data = get_feedback_summary()
    if "error" in data:
        raise HTTPException(status_code=500, detail=data["error"])
    return data


@app.get("/admin/review-queue")
def admin_review_queue(status: str = "pending"):
    """
    Returns review queue items filtered by status.
    status: 'pending' | 'confirmed' | 'dismissed' | 'all'

    Each item shows: input_text, local_category, local_confidence,
    gemini_category, gemini_confidence — everything the admin needs
    to decide the correct label without context switching.
    """
    return get_review_queue(status=status)


@app.post("/admin/review-queue/{review_id}")
def admin_resolve_review(review_id: int, payload: ReviewResolvePayload):
    """
    Resolve a review queue item.

    To confirm: { "confirmed_category": "Plumber" }
    To dismiss: { "dismiss": true }

    Confirmed items write user_correction back to the predictions row,
    making them eligible for /admin/retrain. Dismissed items are ignored
    by the retrain pipeline.
    """
    result = resolve_review_item(
        review_id=review_id,
        confirmed_category=payload.confirmed_category,
        dismiss=payload.dismiss,
    )
    if "error" in result:
        raise HTTPException(status_code=400, detail=result["error"])
    return result


@app.post("/admin/retrain")
async def admin_retrain(min_confidence: float = 0.90, max_per_category: int = 20):
    """
    Merge high-confidence production examples into the local classifier and recompute embeddings.

    Query params:
      - min_confidence (default 0.90): minimum gemini_confidence to accept a row as training data.
      - max_per_category (default 20): cap on new examples added per category.

    Sources (priority order):
      1. Rows with user_correction (human-labelled — highest quality)
      2. Gemini-classified rows with gemini_confidence >= min_confidence

    After merging, the embedding cache is cleared and re-warmed synchronously.
    Returns per-category before/after counts plus the new example totals.
    """
    before_counts = get_example_counts()
    new_examples  = get_retrain_examples(
        min_gemini_confidence=min_confidence,
        max_per_category=max_per_category,
    )

    if not new_examples:
        return {
            "status":  "no_data",
            "message": f"No examples found with gemini_confidence >= {min_confidence}.",
            "counts":  before_counts,
        }

    merge_summary = retrain_from_examples(new_examples)

    # Re-warm embeddings so the next request uses updated centroids
    loop = asyncio.get_event_loop()
    await loop.run_in_executor(None, classifier_warm_up)

    return {
        "status":       "ok",
        "merge_summary": merge_summary,
        "after_counts":  get_example_counts(),
    }


@app.post("/chat")
@limiter.limit("30/minute")
async def chat_endpoint(request: Request, payload: ChatPayload):
    """
    RAG support chatbot — answers questions about the Fixup app.
    Body: { query: str, role: "client" | "handyman" }
    Returns: { answer: str, sources: [{ section, question, language, score }] }
    """
    query = payload.query.strip()
    if not query:
        raise HTTPException(status_code=400, detail="query is required")
    role = payload.role if payload.role in ("client", "handyman") else "client"
    result = await rag_chat(query, role)
    return result


@app.post("/dispatch_text/")
@limiter.limit("20/minute")
async def dispatch_text(request: Request, payload: TextDispatchPayload):
    """
    Receives plain text and returns:
    { status, category, urduSummary, audioBase64, confidence, usedLLM, source, transcript }
    """
    result = await handle_dispatch_text(payload.text)

    if result.get("status") == "error":
        raise HTTPException(status_code=500, detail=result.get("message"))

    if result.get("status") in ("INVALID", "UNCLEAR"):
        return JSONResponse(status_code=400, content=result)

    return result


@app.post("/dispatch_job/")
@limiter.limit("10/minute")
async def dispatch_job(request: Request, file: UploadFile = File(...)):
    """
    Receives an Audio File.
    Returns: { status, category, urduSummary, audioBase64, confidence, usedLLM, source }
    """
    temp_path = await _validate_and_save(file)
    try:
        result = await handle_dispatch_pipeline(temp_path)
    except Exception as e:
        _cleanup(temp_path)
        raise HTTPException(status_code=500, detail=str(e))
    finally:
        _cleanup(temp_path)

    if result.get("status") == "error":
        raise HTTPException(status_code=500, detail=result.get("message"))

    if result.get("status") in ("INVALID", "UNCLEAR"):
        return JSONResponse(status_code=400, content=result)

    return result


@app.post("/dispatch_job_stream/")
@limiter.limit("10/minute")
async def dispatch_job_stream(request: Request, file: UploadFile = File(...)):
    """
    Streaming variant — returns Server-Sent Events.

    SSE event sequence:
        event: meta   data: { status, category, confidence, usedLLM, source }
        event: audio  data: <base64 MP3 chunk>  (repeated)
        event: done   data: {}
        event: error  data: { message }          (on failure)

    The meta event fires as soon as classification is complete, before TTS finishes.
    Connect and start rendering the category label while audio streams in.
    """
    temp_path = await _validate_and_save(file)

    async def event_generator():
        try:
            async for frame in handle_dispatch_pipeline_stream(temp_path):
                yield frame
        finally:
            _cleanup(temp_path)

    return StreamingResponse(
        event_generator(),
        media_type="text/event-stream",
        headers={
            "Cache-Control": "no-cache",
            "X-Accel-Buffering": "no",      # disables nginx proxy buffering
            "Connection": "keep-alive",
        },
    )
