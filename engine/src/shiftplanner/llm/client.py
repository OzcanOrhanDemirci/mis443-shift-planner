"""OpenAI-compatible chat client with record/replay caching (plan §8.7).

Modes:
  live   — call the API (env: LLM_BASE_URL, LLM_API_KEY, LLM_MODEL)
  record — call the API and write every response to data/llm_cache/
  replay — read only from the cache; a miss is an error (tests/notebook)

The engine core stays numpy+stdlib: HTTP uses urllib from the standard
library. No secret ever appears in code, logs or the cache (only the
request payload, which contains no key).
"""
from __future__ import annotations

import hashlib
import json
import os
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from pathlib import Path

DEFAULT_CACHE_DIR = Path(__file__).resolve().parents[3] / "data" / "llm_cache"


class LLMError(RuntimeError):
    pass


@dataclass
class LLMResponse:
    content: str
    model: str
    cached: bool
    prompt_tokens: int = 0
    completion_tokens: int = 0


def cache_key(model: str, prompt_version: str, messages: list[dict],
              params: dict, json_mode: bool) -> str:
    blob = json.dumps(
        {"model": model, "pv": prompt_version, "messages": messages,
         "params": params, "json": json_mode},
        sort_keys=True, ensure_ascii=False,
    )
    return hashlib.sha256(blob.encode("utf-8")).hexdigest()


class LLMClient:
    def __init__(
        self,
        mode: str = "replay",
        *,
        base_url: str | None = None,
        api_key: str | None = None,
        model: str | None = None,
        cache_dir: str | Path | None = None,
        timeout_s: float = 30.0,
        retries: int = 2,
    ):
        if mode not in ("live", "record", "replay"):
            raise ValueError(f"unknown mode {mode!r}")
        self.mode = mode
        self.base_url = base_url or os.environ.get("LLM_BASE_URL", "https://api.openai.com/v1")
        self.api_key = api_key or os.environ.get("LLM_API_KEY", "")
        self.model = model or os.environ.get("LLM_MODEL", "gpt-4o-mini")
        self.cache_dir = Path(cache_dir) if cache_dir else DEFAULT_CACHE_DIR
        self.timeout_s = timeout_s
        self.retries = retries
        self.n_calls = 0

    # ------------------------------------------------------------------ api
    def chat(
        self,
        messages: list[dict],
        *,
        prompt_version: str = "v1",
        json_mode: bool = False,
        params: dict | None = None,
    ) -> LLMResponse:
        params = params or {"temperature": 0.2}
        key = cache_key(self.model, prompt_version, messages, params, json_mode)
        path = self.cache_dir / f"{key}.json"

        if self.mode == "replay":
            if not path.exists():
                raise LLMError(
                    f"replay cache miss for {key}; run scripts/record_llm.py "
                    "with a live key or use MockLLM"
                )
            data = json.loads(path.read_text(encoding="utf-8"))
            return LLMResponse(data["content"], data["model"], True,
                               data.get("prompt_tokens", 0),
                               data.get("completion_tokens", 0))

        content, usage = self._call_api(messages, json_mode, params)
        if self.mode == "record":
            self.cache_dir.mkdir(parents=True, exist_ok=True)
            path.write_text(json.dumps({
                "key": key,
                "model": self.model,
                "prompt_version": prompt_version,
                "messages": messages,
                "params": params,
                "json_mode": json_mode,
                "content": content,
                "prompt_tokens": usage.get("prompt_tokens", 0),
                "completion_tokens": usage.get("completion_tokens", 0),
                "recorded_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
            }, ensure_ascii=False, indent=1), encoding="utf-8")
        return LLMResponse(content, self.model, False,
                           usage.get("prompt_tokens", 0),
                           usage.get("completion_tokens", 0))

    # ------------------------------------------------------------- internals
    def _call_api(self, messages: list[dict], json_mode: bool, params: dict):
        if not self.api_key and self.mode in ("live", "record"):
            raise LLMError("LLM_API_KEY is not set; live/record modes need a key")
        body = {"model": self.model, "messages": messages, **params}
        if json_mode:
            body["response_format"] = {"type": "json_object"}
        req = urllib.request.Request(
            self.base_url.rstrip("/") + "/chat/completions",
            data=json.dumps(body).encode("utf-8"),
            headers={"Content-Type": "application/json",
                     "Authorization": f"Bearer {self.api_key}"},
            method="POST",
        )
        last_err: Exception | None = None
        for attempt in range(self.retries + 1):
            try:
                with urllib.request.urlopen(req, timeout=self.timeout_s) as resp:
                    payload = json.loads(resp.read().decode("utf-8"))
                self.n_calls += 1
                return payload["choices"][0]["message"]["content"], payload.get("usage", {})
            except (urllib.error.URLError, urllib.error.HTTPError, TimeoutError, KeyError) as exc:
                last_err = exc
                time.sleep(1.5 * (attempt + 1))
        raise LLMError(f"LLM call failed after {self.retries + 1} attempts: {last_err}")


def count_cache_files(cache_dir: str | Path | None = None) -> int:
    d = Path(cache_dir) if cache_dir else DEFAULT_CACHE_DIR
    return len(list(d.glob("*.json"))) if d.exists() else 0
