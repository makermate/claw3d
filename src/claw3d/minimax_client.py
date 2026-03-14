"""MiniMax API client for claw3d analysis commands.

Alternative to Gemini for image intent classification. Uses the OpenAI-compatible
chat completions API with MiniMax-M2.5 vision capabilities.

Used by:
  - claw3d analyze  (image intent classification)

Requires: requests (already a dependency)
API key: CLAW3D_MINIMAX_API_KEY | MINIMAX_API_KEY | config file
"""

from __future__ import annotations

import base64
import json
import time
from pathlib import Path
from typing import Any

import requests

MINIMAX_BASE = "https://api.minimax.io/v1"

# Primary model: MiniMax-M2.5 (204K context, multimodal)
MINIMAX_MODEL = "MiniMax-M2.5"


class MiniMaxError(Exception):
    pass


def _b64(path: Path) -> str:
    return base64.b64encode(path.read_bytes()).decode()


def _mime_from_path(path: Path) -> str:
    ext = path.suffix.lower()
    return {
        ".jpg": "image/jpeg", ".jpeg": "image/jpeg",
        ".png": "image/png", ".webp": "image/webp",
        ".gif": "image/gif",
    }.get(ext, "image/jpeg")


def call_json(
    api_key: str,
    system_prompt: str,
    image_path: Path,
    user_text: str,
    annotated_path: Path | None = None,
    model: str = MINIMAX_MODEL,
    timeout: int = 120,
    temperature: float = 0.1,
) -> dict[str, Any]:
    """Call MiniMax with vision input and JSON output. Returns parsed dict.

    Uses the OpenAI-compatible chat completions API.
    Retries once on 429/503 with backoff.
    Raises MiniMaxError on unrecoverable failure.
    """
    url = f"{MINIMAX_BASE}/chat/completions"
    headers = {
        "Authorization": f"Bearer {api_key}",
        "Content-Type": "application/json",
    }

    # Build content parts with images
    content: list[dict[str, Any]] = [
        {
            "type": "image_url",
            "image_url": {
                "url": f"data:{_mime_from_path(image_path)};base64,{_b64(image_path)}"
            },
        },
    ]

    if annotated_path and annotated_path.exists():
        content.append({"type": "text", "text": "The user marked this second image to clarify their intent:"})
        content.append({
            "type": "image_url",
            "image_url": {
                "url": f"data:{_mime_from_path(annotated_path)};base64,{_b64(annotated_path)}"
            },
        })

    content.append({"type": "text", "text": user_text})

    payload = {
        "model": model,
        "messages": [
            {"role": "system", "content": system_prompt + "\n\nYou MUST respond with valid JSON only. No markdown fences, no extra text."},
            {"role": "user", "content": content},
        ],
        "temperature": temperature,
        "max_tokens": 1024,
    }

    last_error = ""
    for attempt in range(3):
        try:
            r = requests.post(url, headers=headers, json=payload, timeout=timeout)
        except requests.RequestException as e:
            last_error = str(e)
            time.sleep(3 * (attempt + 1))
            continue

        if r.status_code in (429, 503):
            last_error = f"HTTP {r.status_code}: {r.text[:200]}"
            wait = min(3 * 2 ** attempt, 30)
            time.sleep(wait)
            continue

        if r.status_code != 200:
            last_error = f"HTTP {r.status_code}: {r.text[:400]}"
            raise MiniMaxError(f"MiniMax API error: {last_error}")

        data = r.json()
        if data.get("error"):
            raise MiniMaxError(f"MiniMax error: {data['error'].get('message', str(data['error']))}")

        raw = (
            data.get("choices", [{}])[0]
            .get("message", {})
            .get("content", "")
        )

        try:
            text = raw.strip()
            if text.startswith("```"):
                text = text.split("```", 2)[1]
                if text.startswith("json"):
                    text = text[4:]
                text = text.rsplit("```", 1)[0]
            return json.loads(text.strip())
        except json.JSONDecodeError as e:
            raise MiniMaxError(f"JSON parse failed: {e}\nRaw output: {raw[:400]}")

    raise MiniMaxError(f"MiniMax request failed after all attempts: {last_error}")
