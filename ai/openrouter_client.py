import json
import os
from typing import Optional
from urllib import error, request


OPENROUTER_API_URL = "https://openrouter.ai/api/v1/chat/completions"
OPENROUTER_MODEL = "deepseek/deepseek-chat"
_APP_REFERER = os.getenv("OPENROUTER_HTTP_REFERER")
_APP_TITLE = os.getenv("OPENROUTER_APP_TITLE", "FixUp AI Service")


def send_chat_completion(
    *,
    api_key: str,
    messages: list[dict[str, str]],
    model: str = OPENROUTER_MODEL,
    max_tokens: Optional[int] = None,
    temperature: Optional[float] = None,
    response_format: Optional[dict] = None,
    timeout: int = 60,
) -> str:
    if not api_key:
        raise RuntimeError("OPENROUTER_API_KEY is not configured.")

    payload: dict = {
        "model": model,
        "messages": messages,
    }
    if max_tokens is not None:
        payload["max_tokens"] = max_tokens
    if temperature is not None:
        payload["temperature"] = temperature
    if response_format is not None:
        payload["response_format"] = response_format

    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json",
    }
    if _APP_REFERER:
        headers["HTTP-Referer"] = _APP_REFERER
    if _APP_TITLE:
        headers["X-OpenRouter-Title"] = _APP_TITLE

    body = json.dumps(payload).encode("utf-8")
    req = request.Request(OPENROUTER_API_URL, data=body, headers=headers, method="POST")

    try:
        with request.urlopen(req, timeout=timeout) as resp:
            data = json.loads(resp.read().decode("utf-8"))
    except error.HTTPError as exc:
        detail = exc.read().decode("utf-8", errors="replace")
        raise RuntimeError(f"OpenRouter HTTP {exc.code}: {detail}") from exc
    except error.URLError as exc:
        raise RuntimeError(f"OpenRouter connection error: {exc.reason}") from exc

    try:
        return data["choices"][0]["message"]["content"].strip()
    except (KeyError, IndexError, AttributeError, TypeError) as exc:
        raise RuntimeError(f"Unexpected OpenRouter response: {data}") from exc
