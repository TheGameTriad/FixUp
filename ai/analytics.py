"""
Analytics module — SQLite-backed prediction logging and stats.
Schema is intentionally flat so it maps directly to a future admin dashboard query.
"""

import sqlite3
from datetime import datetime, timedelta, timezone
from pathlib import Path

DB_PATH = Path(__file__).parent / "analytics.db"

# ---------------------------------------------------------------------------
# DB bootstrap + migration
# ---------------------------------------------------------------------------

# All columns beyond the base schema. _migrate_db() adds these to existing DBs without data loss.
_EXTRA_COLUMNS: dict[str, str] = {
    "local_category":        "TEXT",
    "local_confidence":      "REAL",
    "gemini_category":       "TEXT",
    "gemini_confidence":     "REAL",
    "summary_fallback":      "INTEGER DEFAULT 0",
    "detected_language":     "TEXT",
    "language_probability":  "REAL",
    # Pipeline observability columns
    "language_type":         "TEXT",
    "intent_type":           "TEXT",
    "rejection_stage":       "TEXT",
    "input_quality_reason":  "TEXT",
    "adaptive_threshold":    "REAL",
    # User feedback column
    "user_correction":       "TEXT",
}


def init_db() -> None:
    """Create tables and migrate schema. Safe to call on every startup."""
    with _conn() as conn:
        conn.execute("PRAGMA journal_mode=WAL")
        conn.execute("""
            CREATE TABLE IF NOT EXISTS predictions (
                id                      INTEGER PRIMARY KEY AUTOINCREMENT,
                input_text              TEXT,
                predicted_category      TEXT,
                confidence_score        REAL,
                used_llm                INTEGER NOT NULL DEFAULT 0,
                source                  TEXT,
                timestamp               TEXT,
                final_selected_category TEXT,
                local_category          TEXT,
                local_confidence        REAL,
                gemini_category         TEXT,
                gemini_confidence       REAL,
                summary_fallback        INTEGER DEFAULT 0,
                detected_language       TEXT,
                language_probability    REAL,
                language_type           TEXT,
                intent_type             TEXT,
                rejection_stage         TEXT,
                input_quality_reason    TEXT,
                adaptive_threshold      REAL,
                user_correction         TEXT
            )
        """)
        conn.execute("""
            CREATE TABLE IF NOT EXISTS review_queue (
                id                  INTEGER PRIMARY KEY AUTOINCREMENT,
                prediction_id       INTEGER NOT NULL,
                input_text          TEXT,
                local_category      TEXT,
                local_confidence    REAL,
                gemini_category     TEXT,
                gemini_confidence   REAL,
                status              TEXT NOT NULL DEFAULT 'pending',
                confirmed_category  TEXT,
                created_at          TEXT NOT NULL,
                resolved_at         TEXT
            )
        """)
        conn.commit()
        _migrate_db(conn)


def _migrate_db(conn: sqlite3.Connection) -> None:
    """Add any missing columns to existing DBs without dropping data."""
    existing = {row[1] for row in conn.execute("PRAGMA table_info(predictions)")}
    for col, col_type in _EXTRA_COLUMNS.items():
        if col not in existing:
            conn.execute(f"ALTER TABLE predictions ADD COLUMN {col} {col_type}")
    conn.commit()


# ---------------------------------------------------------------------------
# Internal helpers
# ---------------------------------------------------------------------------

def _conn() -> sqlite3.Connection:
    return sqlite3.connect(DB_PATH)


# ---------------------------------------------------------------------------
# Public API
# ---------------------------------------------------------------------------

def log_prediction(data: dict) -> int | None:
    """
    Persist one prediction row. Unknown keys in data are silently ignored.
    Returns the new row id, or None on error.

    Full key set (all optional — timestamp auto-filled if absent):
        input_text, predicted_category, confidence_score, used_llm,
        source, timestamp, final_selected_category,
        local_category, local_confidence,
        gemini_category, gemini_confidence,
        summary_fallback, detected_language, language_probability
    """
    try:
        with _conn() as conn:
            cursor = conn.execute(
                """
                INSERT INTO predictions (
                    input_text, predicted_category, confidence_score,
                    used_llm, source, timestamp, final_selected_category,
                    local_category, local_confidence,
                    gemini_category, gemini_confidence,
                    summary_fallback, detected_language, language_probability,
                    language_type, intent_type, rejection_stage,
                    input_quality_reason, adaptive_threshold
                ) VALUES (?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?, ?)
                """,
                (
                    data.get("input_text"),
                    data.get("predicted_category"),
                    data.get("confidence_score"),
                    1 if data.get("used_llm") else 0,
                    data.get("source"),
                    data.get("timestamp", datetime.now(timezone.utc).isoformat()),
                    data.get("final_selected_category"),
                    data.get("local_category"),
                    data.get("local_confidence"),
                    data.get("gemini_category"),
                    data.get("gemini_confidence"),
                    1 if data.get("summary_fallback") else 0,
                    data.get("detected_language"),
                    data.get("language_probability"),
                    data.get("language_type"),
                    data.get("intent_type"),
                    data.get("rejection_stage"),
                    data.get("input_quality_reason"),
                    data.get("adaptive_threshold"),
                ),
            )
            conn.commit()
            return cursor.lastrowid
    except Exception as e:
        print(f"WARNING Analytics Log Error: {e}")


def get_stats() -> dict:
    """Aggregate stats for the admin dashboard."""
    try:
        with _conn() as conn:
            total = conn.execute("SELECT COUNT(*) FROM predictions").fetchone()[0]
            if total == 0:
                return {"total_requests": 0}

            llm_used = conn.execute(
                "SELECT COUNT(*) FROM predictions WHERE used_llm = 1"
            ).fetchone()[0]

            avg_conf = conn.execute(
                "SELECT AVG(confidence_score) FROM predictions WHERE confidence_score IS NOT NULL"
            ).fetchone()[0]

            fallback_count = conn.execute(
                "SELECT COUNT(*) FROM predictions WHERE summary_fallback = 1"
            ).fetchone()[0]

            by_category = conn.execute(
                """
                SELECT final_selected_category, COUNT(*) AS cnt
                FROM predictions WHERE final_selected_category IS NOT NULL
                GROUP BY final_selected_category ORDER BY cnt DESC
                """
            ).fetchall()

            by_source = conn.execute(
                "SELECT source, COUNT(*) AS cnt FROM predictions WHERE source IS NOT NULL GROUP BY source"
            ).fetchall()

            by_language = conn.execute(
                "SELECT detected_language, COUNT(*) AS cnt FROM predictions "
                "WHERE detected_language IS NOT NULL GROUP BY detected_language ORDER BY cnt DESC"
            ).fetchall()

            by_language_type = conn.execute(
                "SELECT language_type, COUNT(*) AS cnt FROM predictions "
                "WHERE language_type IS NOT NULL GROUP BY language_type ORDER BY cnt DESC"
            ).fetchall()

            by_intent_type = conn.execute(
                "SELECT intent_type, COUNT(*) AS cnt FROM predictions "
                "WHERE intent_type IS NOT NULL GROUP BY intent_type ORDER BY cnt DESC"
            ).fetchall()

            by_rejection = conn.execute(
                "SELECT rejection_stage, COUNT(*) AS cnt FROM predictions "
                "WHERE rejection_stage IS NOT NULL GROUP BY rejection_stage ORDER BY cnt DESC"
            ).fetchall()

            rejected_count = conn.execute(
                "SELECT COUNT(*) FROM predictions WHERE rejection_stage IS NOT NULL"
            ).fetchone()[0]

            avg_threshold = conn.execute(
                "SELECT AVG(adaptive_threshold) FROM predictions WHERE adaptive_threshold IS NOT NULL"
            ).fetchone()[0]

            cutoff = (datetime.now(timezone.utc) - timedelta(hours=24)).isoformat()
            last_24h = conn.execute(
                "SELECT COUNT(*) FROM predictions WHERE timestamp >= ?", (cutoff,)
            ).fetchone()[0]

            fallback_rate = round(fallback_count / total, 4)

            conf_histogram_rows = conn.execute(
                """
                SELECT ROUND(confidence_score / 0.1) * 0.1 AS bucket, COUNT(*) AS cnt
                FROM predictions
                WHERE confidence_score IS NOT NULL
                GROUP BY bucket
                ORDER BY bucket
                """
            ).fetchall()
            conf_histogram = {f"{r[0]:.1f}": r[1] for r in conf_histogram_rows}

            return {
                "total_requests":         total,
                "last_24h_requests":      last_24h,
                "llm_used_count":         llm_used,
                "local_handled_count":    total - llm_used,
                "llm_usage_rate":         round(llm_used / total, 4),
                "avg_confidence":         round(avg_conf or 0.0, 4),
                "avg_adaptive_threshold": round(avg_threshold or 0.62, 4),
                "summary_fallback_count": fallback_count,
                "summary_fallback_rate":  fallback_rate,
                "fallback_warning":       fallback_rate > 0.05,
                "rejected_count":         rejected_count,
                "rejection_rate":         round(rejected_count / total, 4),
                "by_category":            {r[0]: r[1] for r in by_category},
                "by_source":              {r[0]: r[1] for r in by_source},
                "by_language":            {r[0]: r[1] for r in by_language},
                "by_language_type":       {r[0]: r[1] for r in by_language_type},
                "by_intent_type":         {r[0]: r[1] for r in by_intent_type},
                "by_rejection_stage":          {r[0]: r[1] for r in by_rejection},
                "confidence_histogram":        conf_histogram,
            }
    except Exception as e:
        print(f"WARNING Analytics Stats Error: {e}")
        return {"error": str(e)}


def get_calibration_stats() -> dict:
    """
    Compares local classifier vs Gemini decisions on rows where Gemini was called.
    Used to tune CONFIDENCE_THRESHOLD — find the score band where local == Gemini.

    Returns agreement rate, per-band breakdown, and suggested threshold.
    """
    try:
        with _conn() as conn:
            # Only rows where Gemini classified (has both local and gemini category)
            rows = conn.execute(
                """
                SELECT local_confidence, local_category, gemini_category
                FROM predictions
                WHERE used_llm = 1
                  AND local_category IS NOT NULL
                  AND gemini_category IS NOT NULL
                """
            ).fetchall()

            if not rows:
                return {"message": "No calibration data yet. Need Gemini-routed requests first."}

            total = len(rows)
            agreements = sum(1 for r in rows if r[1] == r[2])
            agreement_rate = round(agreements / total, 4)

            # Break into 0.05-wide confidence bands and measure agreement per band
            bands: dict[str, dict] = {}
            for local_conf, local_cat, gemini_cat in rows:
                if local_conf is None:
                    continue
                band_floor = round(int(local_conf * 20) * 0.05, 2)   # e.g. 0.60, 0.65, 0.70
                key = f"{band_floor:.2f}-{band_floor + 0.05:.2f}"
                if key not in bands:
                    bands[key] = {"total": 0, "agree": 0}
                bands[key]["total"] += 1
                if local_cat == gemini_cat:
                    bands[key]["agree"] += 1

            band_rates = {
                band: {
                    "total":        v["total"],
                    "agree":        v["agree"],
                    "agree_rate":   round(v["agree"] / v["total"], 4),
                }
                for band, v in sorted(bands.items())
            }

            # Suggested threshold: lowest confidence band where agree_rate >= 0.90
            suggested = None
            for band, stats in sorted(band_rates.items()):
                if stats["agree_rate"] >= 0.90:
                    suggested = float(band.split("-")[0])
                    break

            avg_adaptive = conn.execute(
                "SELECT AVG(adaptive_threshold) FROM predictions WHERE adaptive_threshold IS NOT NULL"
            ).fetchone()[0]

            return {
                "calibration_sample_size":  total,
                "overall_agreement_rate":   agreement_rate,
                "by_confidence_band":       band_rates,
                "suggested_threshold":      suggested,
                "avg_adaptive_threshold":   round(avg_adaptive or 0.62, 4),
            }
    except Exception as e:
        print(f"WARNING Calibration Stats Error: {e}")
        return {"error": str(e)}


def load_calibrated_threshold(min_sample: int = 50) -> float | None:
    """
    Returns suggested_threshold from calibration data if sample size >= min_sample, else None.
    Called at startup to auto-tune the classifier base threshold.
    """
    try:
        with _conn() as conn:
            rows = conn.execute(
                """
                SELECT local_confidence, local_category, gemini_category
                FROM predictions
                WHERE used_llm = 1
                  AND local_category IS NOT NULL
                  AND gemini_category IS NOT NULL
                """
            ).fetchall()

        if len(rows) < min_sample:
            return None

        bands: dict[str, dict] = {}
        for local_conf, local_cat, gemini_cat in rows:
            if local_conf is None:
                continue
            band_floor = round(int(local_conf * 20) * 0.05, 2)
            key = f"{band_floor:.2f}"
            if key not in bands:
                bands[key] = {"total": 0, "agree": 0}
            bands[key]["total"] += 1
            if local_cat == gemini_cat:
                bands[key]["agree"] += 1

        for band_key in sorted(bands):
            v = bands[band_key]
            if v["total"] > 0 and v["agree"] / v["total"] >= 0.90:
                return float(band_key)

        return None
    except Exception as e:
        print(f"WARNING load_calibrated_threshold Error: {e}")
        return None


def submit_feedback(prediction_id: int, correct_category: str) -> dict:
    """
    Record a human correction for a prediction row.
    Returns {"ok": True} on success or {"error": str} on failure.
    Used by /feedback endpoint to close the supervised learning loop.
    """
    try:
        with _conn() as conn:
            updated = conn.execute(
                "UPDATE predictions SET user_correction = ? WHERE id = ?",
                (correct_category, prediction_id),
            ).rowcount
            conn.commit()
        if updated == 0:
            return {"error": f"No prediction found with id={prediction_id}"}
        return {"ok": True}
    except Exception as e:
        print(f"WARNING Feedback Error: {e}")
        return {"error": str(e)}


def get_feedback_summary() -> dict:
    """
    Summarises human corrections: agreement rate between predicted and corrected categories,
    and per-category correction breakdown. Used by /admin/feedback endpoint.
    """
    try:
        with _conn() as conn:
            rows = conn.execute(
                """
                SELECT final_selected_category, user_correction
                FROM predictions
                WHERE user_correction IS NOT NULL
                """
            ).fetchall()

        if not rows:
            return {"message": "No feedback submitted yet."}

        total = len(rows)
        agreed = sum(1 for pred, corr in rows if pred == corr)
        corrections: dict[str, dict] = {}
        for pred, corr in rows:
            key = pred or "unknown"
            if key not in corrections:
                corrections[key] = {"total": 0, "agreed": 0, "corrected_to": {}}
            corrections[key]["total"] += 1
            if pred == corr:
                corrections[key]["agreed"] += 1
            else:
                corrections[key]["corrected_to"][corr] = corrections[key]["corrected_to"].get(corr, 0) + 1

        return {
            "total_feedback":   total,
            "agreement_rate":   round(agreed / total, 4),
            "by_category":      corrections,
        }
    except Exception as e:
        print(f"WARNING Feedback Summary Error: {e}")
        return {"error": str(e)}


def get_retrain_examples(
    min_gemini_confidence: float = 0.90,
    max_per_category: int = 20,
) -> dict[str, list[str]]:
    """
    Pull high-quality training examples from the analytics DB.

    Priority order (highest first):
      1. Rows with user_correction (human-labelled ground truth — includes review queue confirmations)
      2. Gemini rows where local == gemini (both agree — no human review needed)

    Deliberately EXCLUDED:
      - Gemini-only rows where local disagreed and no human confirmed → these sit in
        review_queue as 'pending' and must be resolved before entering training.

    Returns {category: [input_text, ...]} — ready to merge into CATEGORIES.
    Caps at max_per_category per category to avoid embedding centroid drift.
    """
    try:
        with _conn() as conn:
            # Tier 1: human-corrected rows (highest quality — direct feedback + review queue confirmations)
            corrected = conn.execute(
                """
                SELECT user_correction AS category, input_text
                FROM predictions
                WHERE user_correction IS NOT NULL
                  AND input_text IS NOT NULL
                  AND LENGTH(TRIM(input_text)) > 5
                ORDER BY id DESC
                """
            ).fetchall()

            # Tier 2: high-confidence Gemini rows where local classifier agreed
            # local_category == gemini_category means both agreed — no mismatch, safe to use
            gemini_rows = conn.execute(
                """
                SELECT gemini_category AS category, input_text
                FROM predictions
                WHERE gemini_category IS NOT NULL
                  AND gemini_confidence >= ?
                  AND local_category IS NOT NULL
                  AND local_category = gemini_category
                  AND input_text IS NOT NULL
                  AND LENGTH(TRIM(input_text)) > 5
                  AND user_correction IS NULL
                ORDER BY gemini_confidence DESC
                """,
                (min_gemini_confidence,),
            ).fetchall()

        result: dict[str, list[str]] = {}
        for category, text in list(corrected) + list(gemini_rows):
            if not category or not text:
                continue
            bucket = result.setdefault(category, [])
            if len(bucket) < max_per_category and text not in bucket:
                bucket.append(text)

        return result
    except Exception as e:
        print(f"WARNING get_retrain_examples Error: {e}")
        return {}


# ---------------------------------------------------------------------------
# Review queue
# ---------------------------------------------------------------------------

def add_to_review_queue(
    prediction_id: int,
    input_text: str,
    local_category: str,
    local_confidence: float,
    gemini_category: str,
    gemini_confidence: float,
) -> None:
    """
    Insert a local-vs-Gemini mismatch into the review queue for admin resolution.
    Skips insert if an identical prediction_id already exists (idempotent).
    """
    try:
        with _conn() as conn:
            exists = conn.execute(
                "SELECT 1 FROM review_queue WHERE prediction_id = ?", (prediction_id,)
            ).fetchone()
            if exists:
                return
            conn.execute(
                """
                INSERT INTO review_queue
                    (prediction_id, input_text, local_category, local_confidence,
                     gemini_category, gemini_confidence, status, created_at)
                VALUES (?, ?, ?, ?, ?, ?, 'pending', ?)
                """,
                (
                    prediction_id, input_text, local_category, local_confidence,
                    gemini_category, gemini_confidence,
                    datetime.now(timezone.utc).isoformat(),
                ),
            )
            conn.commit()
    except Exception as e:
        print(f"WARNING add_to_review_queue Error: {e}")


def get_review_queue(status: str = "pending") -> list[dict]:
    """
    Return review queue rows filtered by status ('pending' | 'confirmed' | 'dismissed' | 'all').
    """
    try:
        with _conn() as conn:
            if status == "all":
                rows = conn.execute(
                    """
                    SELECT id, prediction_id, input_text, local_category, local_confidence,
                           gemini_category, gemini_confidence, status,
                           confirmed_category, created_at, resolved_at
                    FROM review_queue ORDER BY created_at DESC
                    """
                ).fetchall()
            else:
                rows = conn.execute(
                    """
                    SELECT id, prediction_id, input_text, local_category, local_confidence,
                           gemini_category, gemini_confidence, status,
                           confirmed_category, created_at, resolved_at
                    FROM review_queue WHERE status = ? ORDER BY created_at DESC
                    """,
                    (status,),
                ).fetchall()

        keys = [
            "id", "prediction_id", "input_text", "local_category", "local_confidence",
            "gemini_category", "gemini_confidence", "status",
            "confirmed_category", "created_at", "resolved_at",
        ]
        return [dict(zip(keys, row)) for row in rows]
    except Exception as e:
        print(f"WARNING get_review_queue Error: {e}")
        return []


def resolve_review_item(review_id: int, confirmed_category: str | None, dismiss: bool = False) -> dict:
    """
    Resolve a review queue item.

    - dismiss=True  → sets status='dismissed', no training signal produced.
    - otherwise     → sets status='confirmed', writes confirmed_category back to the
                       predictions row as user_correction so /admin/retrain picks it up.

    Returns {"ok": True} or {"error": str}.
    """
    try:
        now = datetime.now(timezone.utc).isoformat()
        with _conn() as conn:
            row = conn.execute(
                "SELECT prediction_id FROM review_queue WHERE id = ?", (review_id,)
            ).fetchone()
            if not row:
                return {"error": f"No review item with id={review_id}"}

            prediction_id = row[0]

            if dismiss:
                conn.execute(
                    "UPDATE review_queue SET status='dismissed', resolved_at=? WHERE id=?",
                    (now, review_id),
                )
            else:
                if not confirmed_category:
                    return {"error": "confirmed_category required when not dismissing"}
                conn.execute(
                    """
                    UPDATE review_queue
                    SET status='confirmed', confirmed_category=?, resolved_at=?
                    WHERE id=?
                    """,
                    (confirmed_category, now, review_id),
                )
                # Write back to predictions so retrain picks it up
                conn.execute(
                    "UPDATE predictions SET user_correction=? WHERE id=?",
                    (confirmed_category, prediction_id),
                )
            conn.commit()
        return {"ok": True}
    except Exception as e:
        print(f"WARNING resolve_review_item Error: {e}")
        return {"error": str(e)}
