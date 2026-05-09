import asyncio
import os
from typing import Optional

from dotenv import load_dotenv
from google import genai
from pinecone import Pinecone

load_dotenv()

_PINECONE_API_KEY = os.getenv("PINECONE_API_KEY")
_RAG_GEMINI_KEY   = os.getenv("RAG_GEMINI_API_KEY")
_PINECONE_HOST    = "https://fixup-chatbot-cqq4mn1.svc.aped-4627-b74a.pinecone.io"
_INDEX_NAME       = "fixup-chatbot"
_EMBED_MODEL      = "multilingual-e5-large"
_TOP_K            = 6
_MIN_SCORE        = 0.45

_RAG_SYSTEM_PROMPT = (
    "You are Fixup's friendly customer support assistant. "
    "Fixup is a Pakistani mobile app that connects Clients (people who need home repairs) "
    "with Handymen (skilled tradespeople like electricians, plumbers, carpenters, and painters).\n\n"
    "Rules:\n"
    "1. Answer ONLY using the provided context. Do not invent information.\n"
    "2. Be concise and friendly. No long-winded responses.\n"
    "3. If the context does not contain enough information to answer, respond with:\n"
    "   English: \"I'm not sure about that. Please contact Fixup support for assistance.\"\n"
    "   Roman Urdu: \"Mujhe is ke baare mein pata nahi. Fixup support se rabta karein.\"\n"
    "4. Detect the user's language (English or Roman Urdu) and reply in the same language.\n"
    "5. Do NOT repeat the question. Get straight to the answer.\n"
    "6. The user is a [ROLE]. Tailor your answer to their perspective when relevant.\n"
    "CRITICAL: Return ONLY the answer text. No markdown headers, no lists unless needed."
)

try:
    _pc    = Pinecone(api_key=_PINECONE_API_KEY)
    _index = _pc.Index(_INDEX_NAME, host=_PINECONE_HOST)
    print("RAG Pinecone client initialized.")
except Exception as e:
    print(f"WARNING RAG Pinecone init error: {e}")
    _pc    = None
    _index = None

try:
    _rag_gemini = genai.Client(api_key=_RAG_GEMINI_KEY)
    print("RAG Gemini client initialized.")
except Exception as e:
    print(f"WARNING RAG Gemini init error: {e}")
    _rag_gemini = None


def _embed(text: str, input_type: str = "query") -> Optional[list[float]]:
    if not _pc:
        return None
    resp = _pc.inference.embed(
        model=_EMBED_MODEL,
        inputs=[text],
        parameters={"input_type": input_type, "truncate": "END"},
    )
    return resp[0].values


def _retrieve(query: str) -> list:
    if not _index:
        return []
    vector = _embed(query, input_type="query")
    if not vector:
        return []
    results = _index.query(
        vector=vector,
        top_k=_TOP_K,
        include_metadata=True,
        namespace="",
    )
    return [m for m in results.matches if m.score >= _MIN_SCORE]


def _build_context(matches: list) -> str:
    return "\n\n---\n\n".join(
        m.metadata.get("text", "") for m in matches if m.metadata
    )


def _generate(query: str, context: str, role: str) -> str:
    if not _rag_gemini:
        return "Support service is temporarily unavailable. Please try again later."
    system = _RAG_SYSTEM_PROMPT.replace("[ROLE]", role.capitalize())
    prompt = f"Context:\n{context}\n\nUser: {query}"
    try:
        resp = _rag_gemini.models.generate_content(
            model="gemini-2.5-flash-lite",
            contents=prompt,
            config={"system_instruction": system},
        )
        return resp.text.strip()
    except Exception as e:
        print(f"ERROR RAG Gemini generation error: {e}")
        return "Something went wrong. Please try again."


def _looks_english(text: str) -> bool:
    letters = [c for c in text if c.isalpha()]
    if not letters:
        return True
    ascii_count = sum(1 for c in letters if ord(c) < 128)
    return (ascii_count / len(letters)) > 0.6


async def chat(query: str, role: str = "client") -> dict:
    loop = asyncio.get_event_loop()

    matches = await loop.run_in_executor(None, _retrieve, query)

    if not matches:
        no_answer = (
            "I'm not sure about that. Please contact Fixup support for assistance."
            if _looks_english(query)
            else "Mujhe is ke baare mein pata nahi. Fixup support se rabta karein."
        )
        return {"answer": no_answer, "sources": []}

    context = _build_context(matches)
    answer  = await loop.run_in_executor(None, _generate, query, context, role)

    sources = [
        {
            "section":  m.metadata.get("section", ""),
            "question": m.metadata.get("question", ""),
            "language": m.metadata.get("language", "en"),
            "score":    round(m.score, 4),
        }
        for m in matches
        if m.metadata
    ]

    return {"answer": answer, "sources": sources}
