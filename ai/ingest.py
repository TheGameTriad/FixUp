#!/usr/bin/env python3
"""
KB ingestion — parse both KB markdown files, embed with Pinecone inference,
upsert into fixup-chatbot index.

Run:   python ingest.py
Safe to re-run — upserts are idempotent (same IDs overwrite existing vectors).
"""

import os
import re
import sys
from pathlib import Path

from dotenv import load_dotenv
from pinecone import Pinecone

load_dotenv()

PINECONE_API_KEY = os.getenv("PINECONE_API_KEY")
PINECONE_HOST    = "https://fixup-chatbot-cqq4mn1.svc.aped-4627-b74a.pinecone.io"
INDEX_NAME       = "fixup-chatbot"
EMBED_MODEL      = "multilingual-e5-large"
BATCH_SIZE       = 50

KB_FILES = [
    ("../KNOWLEDGE_BASE.md",            "en"),
    ("../KNOWLEDGE_BASE_ROMAN_URDU.md", "roman_urdu"),
]


def parse_kb(filepath: str, language: str) -> list[dict]:
    with open(filepath, encoding="utf-8") as f:
        content = f.read()

    chunks: list[dict] = []
    cid = 0

    # Split into sections by H2 headings
    section_re  = re.compile(r'^## (.+)$', re.MULTILINE)
    sec_matches = list(section_re.finditer(content))

    for idx, sec_match in enumerate(sec_matches):
        section_title = sec_match.group(1).strip()
        body_start    = sec_match.end()
        body_end      = sec_matches[idx + 1].start() if idx + 1 < len(sec_matches) else len(content)
        body          = content[body_start:body_end]

        # ── Strategy 1: ### subheadings ──────────────────────────────────────
        sub_re      = re.compile(r'^### (.+)$', re.MULTILINE)
        sub_matches = list(sub_re.finditer(body))

        if sub_matches:
            for sidx, sub in enumerate(sub_matches):
                question  = sub.group(1).strip()
                ans_start = sub.end()
                ans_end   = sub_matches[sidx + 1].start() if sidx + 1 < len(sub_matches) else len(body)
                answer    = body[ans_start:ans_end].strip()
                if not answer:
                    continue
                chunks.append({
                    "id":       f"{language}_{cid:04d}",
                    "text":     f"{question}\n\n{answer}",
                    "question": question,
                    "section":  section_title,
                    "language": language,
                })
                cid += 1
            continue

        # ── Strategy 2: **Q:** FAQ format ────────────────────────────────────
        faq_re = re.compile(
            r'\*\*Q:\s*([^\n]+?)\*\*\s*\nA:\s*(.+?)(?=\n\*\*Q:|\Z)',
            re.DOTALL,
        )
        faq_matches = list(faq_re.finditer(body))

        if faq_matches:
            for faq in faq_matches:
                question = faq.group(1).strip()
                answer   = faq.group(2).strip()
                chunks.append({
                    "id":       f"{language}_{cid:04d}",
                    "text":     f"{question}\n\n{answer}",
                    "question": question,
                    "section":  section_title,
                    "language": language,
                })
                cid += 1
            continue

        # ── Strategy 3: plain intro section (e.g. "What is Fixup?") ──────────
        clean = re.sub(r'^>.*$', '', body, flags=re.MULTILINE)
        clean = re.sub(r'^---+$', '', clean, flags=re.MULTILINE)
        clean = re.sub(r'\n{3,}', '\n\n', clean).strip()
        if clean and len(clean.split()) >= 15:
            chunks.append({
                "id":       f"{language}_{cid:04d}",
                "text":     f"{section_title}\n\n{clean}",
                "question": section_title,
                "section":  section_title,
                "language": language,
            })
            cid += 1

    return chunks


def _batch(lst: list, n: int):
    for i in range(0, len(lst), n):
        yield lst[i:i + n]


def main() -> None:
    if not PINECONE_API_KEY:
        print("ERROR: PINECONE_API_KEY not set in .env")
        sys.exit(1)

    pc    = Pinecone(api_key=PINECONE_API_KEY)
    index = pc.Index(INDEX_NAME, host=PINECONE_HOST)

    base       = Path(__file__).parent
    all_chunks: list[dict] = []

    print("Parsing knowledge base files...")
    for rel, lang in KB_FILES:
        fpath = (base / rel).resolve()
        if not fpath.exists():
            print(f"  SKIP: {fpath} not found")
            continue
        chunks = parse_kb(str(fpath), lang)
        print(f"  {lang:12s}: {len(chunks):3d} chunks  ({fpath.name})")
        all_chunks.extend(chunks)

    if not all_chunks:
        print("No chunks parsed. Exiting.")
        sys.exit(1)

    print(f"\nTotal: {len(all_chunks)} chunks — embedding and upserting...")

    upserted = 0
    for batch in _batch(all_chunks, BATCH_SIZE):
        texts = [c["text"] for c in batch]

        embeddings = pc.inference.embed(
            model=EMBED_MODEL,
            inputs=texts,
            parameters={"input_type": "passage", "truncate": "END"},
        )

        vectors = [
            {
                "id":     chunk["id"],
                "values": emb.values,
                "metadata": {
                    "text":     chunk["text"],
                    "question": chunk["question"],
                    "section":  chunk["section"],
                    "language": chunk["language"],
                },
            }
            for chunk, emb in zip(batch, embeddings)
        ]

        index.upsert(vectors=vectors, namespace="")
        upserted += len(vectors)
        print(f"  Upserted {upserted}/{len(all_chunks)}")

    print(f"\nDone. {upserted} vectors in '{INDEX_NAME}'.")
    stats = index.describe_index_stats()
    print(f"Index total vectors: {stats.total_vector_count}")


if __name__ == "__main__":
    main()
