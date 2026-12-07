"""Decision step used by CoachAgent. Tools see only the request, never a database."""

import json
import logging
import urllib.error
import urllib.request
from pathlib import Path

from agent.tools.hint_tool import lookup_hint

log = logging.getLogger("agent.coach")
PROMPT_PATH = Path(__file__).resolve().parents[1] / "prompts" / "coach_system.txt"


def load_prompt() -> str:
    return PROMPT_PATH.read_text(encoding="utf-8").strip()


def decide_mock(message: str) -> tuple[str, str]:
    tool, text = lookup_hint(message)
    return f"hint:{tool}", text


def decide_openai(message: str, api_key: str, model: str, transport=None) -> str:
    prompt = load_prompt()
    if transport is not None:
        return transport(prompt, message)
    payload = {
        "model": model,
        "messages": [
            {"role": "system", "content": prompt},
            {"role": "user", "content": message},
        ],
    }
    request = urllib.request.Request(
        "https://api.openai.com/v1/chat/completions",
        data=json.dumps(payload).encode("utf-8"),
        headers={"Content-Type": "application/json", "Authorization": f"Bearer {api_key}"},
        method="POST",
    )
    with urllib.request.urlopen(request, timeout=8) as response:
        body = json.loads(response.read().decode("utf-8"))
    return body["choices"][0]["message"]["content"].strip()


def safe_openai(message: str, api_key: str, model: str, transport=None) -> tuple[str, str, str | None]:
    try:
        text = decide_openai(message, api_key, model, transport)
        return "openai", text, None
    except (urllib.error.URLError, TimeoutError, KeyError, json.JSONDecodeError, OSError) as exc:
        log.warning("openai fallback: %s", exc)
        tool, text = decide_mock(message)
        return tool, text, str(exc)
