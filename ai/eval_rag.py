#!/usr/bin/env python3
"""
RAG accuracy evaluation — runs sample queries and reports similarity scores
and generated answers.

Run: python eval_rag.py
"""

import asyncio

_RED    = "\033[91m"
_YELLOW = "\033[93m"
_GREEN  = "\033[92m"
_CYAN   = "\033[96m"
_BOLD   = "\033[1m"
_RESET  = "\033[0m"

TEST_QUERIES = [
    # (query, description)
    ("How do I register as a client?",                    "EN — client registration"),
    ("How do I post a job request?",                      "EN — posting a job"),
    ("What is Fixup?",                                    "EN — app intro"),
    ("Can I be both a client and a handyman?",            "EN — dual roles"),
    ("How do I accept an offer from a handyman?",         "EN — accepting offer"),
    ("What happens if no handymen bid on my job?",        "EN — no bids troubleshooting"),
    ("How do I delete my account?",                       "EN — account deletion"),
    ("Is Fixup free to use?",                             "EN — FAQ pricing"),
    ("How do I contact a handyman after accepting?",      "EN — post-accept contact"),
    ("What does job status assigned mean?",               "EN — job status"),
    # Roman Urdu
    ("Mein registration kesay kar sakta hun?",            "RU — registration"),
    ("Job post kesay karte hain?",                        "RU — post job"),
    ("mera password bhool gaya kya karun",                "RU — forgot password"),
    ("offer accept karna hai mujhe",                      "RU — accept offer"),
    ("account delete karna hai",                          "RU — delete account"),
    ("notifications kyun nahi aa rahi?",                  "RU — notifications off"),
    ("kya main client aur handyman dono ban sakta hun?",  "RU — dual roles"),
    ("login nahi ho raha mera",                           "RU — login issue"),
    ("review kaise dein?",                                "RU — how to review"),
    ("offer submit fail kyu ho raha hai?",                "RU — offer submit error"),
    # Edge cases
    ("I want to order a pizza",                           "EDGE — off-topic English"),
    ("mujhe pizza chahiye",                               "EDGE — off-topic Roman Urdu"),
]


def _score_color(score: float) -> str:
    if score >= 0.70:
        return f"{_GREEN}{score:.4f}{_RESET}"
    elif score >= 0.50:
        return f"{_YELLOW}{score:.4f}{_RESET}"
    return f"{_RED}{score:.4f}{_RESET}"


async def run_eval() -> None:
    from rag import _retrieve, _build_context, _generate

    passed = warned = failed = 0
    loop = asyncio.get_event_loop()

    for query, description in TEST_QUERIES:
        print(f"\n{'─' * 70}")
        print(f"{_BOLD}{_CYAN}[{description}]{_RESET}")
        print(f"Query : {query}")

        matches = await loop.run_in_executor(None, _retrieve, query)

        if not matches:
            print(f"{_RED}  ✗ No matches above threshold — retrieval FAILED{_RESET}")
            print("  Answer: [fallback — no context retrieved]")
            failed += 1
            continue

        top_score = matches[0].score
        print(f"\n  Top {min(3, len(matches))} retrieved chunks:")
        for i, m in enumerate(matches[:3]):
            meta      = m.metadata or {}
            lang_flag = "EN" if meta.get("language") == "en" else "RU"
            print(
                f"  {i+1}. [{lang_flag}] {meta.get('section', '')[:45]:<45}  "
                f"score={_score_color(m.score)}"
            )
            print(f"       Q: {meta.get('question', '')[:75]}")

        if top_score >= 0.70:
            status = f"{_GREEN}PASS{_RESET}"
            passed += 1
        elif top_score >= 0.50:
            status = f"{_YELLOW}WARN{_RESET}"
            warned += 1
        else:
            status = f"{_RED}FAIL{_RESET}"
            failed += 1

        print(f"\n  Retrieval: {status}  (top={top_score:.4f})")

        context = _build_context(matches)
        answer  = await loop.run_in_executor(None, _generate, query, context, "client")
        print(f"  Answer  : {answer}")

    total = len(TEST_QUERIES)
    print(f"\n{'═' * 70}")
    print(
        f"{_BOLD}RESULTS  {_GREEN}{passed} PASS{_RESET}{_BOLD}  "
        f"{_YELLOW}{warned} WARN{_RESET}{_BOLD}  "
        f"{_RED}{failed} FAIL{_RESET}{_BOLD}  "
        f"/ {total} total{_RESET}"
    )
    print(f"Pass rate: {round(passed / total * 100)}%  "
          f"(PASS + WARN: {round((passed + warned) / total * 100)}%)")
    print('═' * 70)


if __name__ == "__main__":
    asyncio.run(run_eval())
