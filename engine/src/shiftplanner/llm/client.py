"""Claude client with record/replay caching (plan §8.7).

Calls the Anthropic Messages API through the official `anthropic` SDK.

Modes:
  live   - call the API
  record - call the API and write every reply to data/llm_cache/; a reply
           that is already recorded is read from the cache, not paid twice
  replay - read only from the cache; a miss is an error (tests/notebook)

Environment: ANTHROPIC_API_KEY (the key), LLM_MODEL (optional, default
claude-haiku-5-5).

The engine core stays numpy+stdlib: the SDK is an optional extra
(`pip install "shiftplanner[llm]"`) imported only when a live or record
call is made. Replay and MockLLM work without it. No secret ever appears
in code, logs or the cache (a cache file holds the request and the reply,
neither of which contains the key).
"""
from __future__ import annotations

import hashlib
import json
import os
import time
from dataclasses import dataclass
from pathlib import Path

# the repository's data/ folder, next to the message dataset
DEFAULT_CACHE_DIR = Path(__file__).resolve().parents[4] / "data" / "llm_cache"
DEFAULT_MODEL = "claude-haiku-5-5"
DEFAULT_EFFORT = "low"
DEFAULT_MAX_TOKENS = 4000
EFFORTS = ("low", "medium", "high", "xhigh", "max")

# claude-haiku-5-5, USD per million tokens (prompts up to 100K tokens)
PRICE_INPUT_PER_MTOK = 0.10
PRICE_OUTPUT_PER_MTOK = 0.50


def cost_usd(input_tokens: int, output_tokens: int) -> float:
    return (input_tokens * PRICE_INPUT_PER_MTOK
            + output_tokens * PRICE_OUTPUT_PER_MTOK) / 1_000_000


class LLMError(RuntimeError):
    """An LLM call that produced no usable reply.

    `reason` says why: "refusal" (the model declined), "max_tokens" (the
    reply was cut off), "empty", "auth", "config", "cache_miss" or "api".
    """

    def __init__(self, message: str, reason: str = "api"):
        super().__init__(message)
        self.reason = reason


@dataclass
class LLMResponse:
    content: str
    model: str
    cached: bool
    input_tokens: int = 0
    output_tokens: int = 0
    stop_reason: str = "end_turn"


def split_system(messages: list[dict]) -> tuple[str, list[dict]]:
    """Callers pass the system prompt as a leading {"role": "system"} entry;
    the Messages API takes it as a separate top-level field."""
    system = [m["content"] for m in messages if m["role"] == "system"]
    turns = [{"role": m["role"], "content": m["content"]}
             for m in messages if m["role"] != "system"]
    return "\n\n".join(system), turns


def cache_key(model: str, prompt_version: str, system: str, messages: list[dict],
              schema: dict | None, effort: str) -> str:
    """Covers everything that changes the reply. `max_tokens` is left out on
    purpose: it can only cut a reply off, and a cut-off reply is never
    recorded."""
    blob = json.dumps(
        {"model": model, "pv": prompt_version, "system": system,
         "messages": messages, "schema": schema, "effort": effort},
        sort_keys=True, ensure_ascii=False,
    )
    return hashlib.sha256(blob.encode("utf-8")).hexdigest()


class LLMClient:
    def __init__(
        self,
        mode: str = "replay",
        *,
        api_key: str | None = None,
        model: str | None = None,
        cache_dir: str | Path | None = None,
        timeout_s: float = 120.0,
        retries: int = 2,
        sdk_client=None,
    ):
        if mode not in ("live", "record", "replay"):
            raise ValueError(f"unknown mode {mode!r}")
        self.mode = mode
        self.api_key = api_key
        self.model = model or os.environ.get("LLM_MODEL") or DEFAULT_MODEL
        self.cache_dir = Path(cache_dir) if cache_dir else DEFAULT_CACHE_DIR
        self.timeout_s = timeout_s
        self.retries = retries
        self._sdk_client = sdk_client  # an anthropic.Anthropic, or a test double
        # what this client spent on the API (cache hits cost nothing)
        self.n_calls = 0
        self.input_tokens = 0
        self.output_tokens = 0
        self.last_error: LLMError | None = None
        self.replayed: set[str] = set()  # cache files this client has read

    # ------------------------------------------------------------------ api
    def chat(
        self,
        messages: list[dict],
        *,
        prompt_version: str = "v1",
        schema: dict | None = None,
        effort: str = DEFAULT_EFFORT,
        max_tokens: int = DEFAULT_MAX_TOKENS,
    ) -> LLMResponse:
        """One model reply as text. With `schema` (a JSON schema) the reply is
        a JSON document that follows it (structured outputs)."""
        if effort not in EFFORTS:
            raise ValueError(f"unknown effort {effort!r}")
        system, turns = split_system(messages)
        key = cache_key(self.model, prompt_version, system, turns, schema, effort)
        path = self.cache_dir / f"{key}.json"

        if self.mode in ("replay", "record") and path.exists():
            data = json.loads(path.read_text(encoding="utf-8"))
            self.replayed.add(path.name)
            return LLMResponse(data["content"], data["model"], True,
                               data.get("input_tokens", 0),
                               data.get("output_tokens", 0),
                               data.get("stop_reason", "end_turn"))
        if self.mode == "replay":
            raise LLMError(
                f"replay cache miss for {key}; run scripts/record_llm.py "
                "with a key or use MockLLM", reason="cache_miss")

        try:
            resp = self._call_api(system, turns, schema, effort, max_tokens)
        except LLMError as exc:
            # callers with a fallback path swallow the error; this keeps the
            # reason readable for whoever drives the client
            self.last_error = exc
            raise
        if self.mode == "record":
            self.cache_dir.mkdir(parents=True, exist_ok=True)
            path.write_text(json.dumps({
                "key": key,
                "model": self.model,
                "prompt_version": prompt_version,
                "effort": effort,
                "system": system,
                "messages": turns,
                "schema": schema,
                "content": resp.content,
                "stop_reason": resp.stop_reason,
                "input_tokens": resp.input_tokens,
                "output_tokens": resp.output_tokens,
                "recorded_at": time.strftime("%Y-%m-%dT%H:%M:%S"),
            }, ensure_ascii=False, indent=1), encoding="utf-8")
        return resp

    @property
    def cost_usd(self) -> float:
        return cost_usd(self.input_tokens, self.output_tokens)

    # ------------------------------------------------------------- internals
    def _sdk(self):
        if self._sdk_client is None:
            try:
                import anthropic
            except ImportError as exc:
                raise LLMError(
                    "the anthropic package is not installed; live/record modes "
                    'need it (pip install "shiftplanner[llm]")',
                    reason="config") from exc
            key = self.api_key or os.environ.get("ANTHROPIC_API_KEY")
            if not key:
                raise LLMError(
                    "ANTHROPIC_API_KEY is not set; live/record modes need a key",
                    reason="auth")
            self._sdk_client = anthropic.Anthropic(
                api_key=key, timeout=self.timeout_s, max_retries=self.retries)
        return self._sdk_client

    def _call_api(self, system: str, turns: list[dict], schema: dict | None,
                  effort: str, max_tokens: int) -> LLMResponse:
        sdk = self._sdk()
        # Thinking is adaptive by default on this model and effort is its
        # only depth control; sampling parameters are not accepted.
        output_config: dict = {"effort": effort}
        if schema is not None:
            output_config["format"] = {"type": "json_schema", "schema": schema}
        request: dict = {
            "model": self.model,
            "max_tokens": max_tokens,
            "messages": turns,
            "output_config": output_config,
        }
        if system:
            request["system"] = system
        try:
            # streamed so that a long reply cannot hit an HTTP timeout
            with sdk.messages.stream(**request) as stream:
                message = stream.get_final_message()
        except Exception as exc:  # noqa: BLE001 - mapped below, else re-raised
            err = _translate_sdk_error(exc)
            if err is None:
                raise
            raise err from exc

        usage = getattr(message, "usage", None)
        tokens_in = int(getattr(usage, "input_tokens", 0) or 0)
        tokens_out = int(getattr(usage, "output_tokens", 0) or 0)
        self.n_calls += 1
        self.input_tokens += tokens_in
        self.output_tokens += tokens_out

        # stop_reason comes first: a refused or cut-off reply may carry no
        # text, or text that does not follow the schema
        stop = getattr(message, "stop_reason", None)
        if stop == "refusal":
            details = getattr(message, "stop_details", None)
            category = getattr(details, "category", None)
            raise LLMError(
                "the model declined the request"
                + (f" (category: {category})" if category else ""),
                reason="refusal")
        if stop == "max_tokens":
            raise LLMError(
                f"the reply was cut off at max_tokens={max_tokens}",
                reason="max_tokens")
        # a reply can begin with thinking blocks: read blocks by type
        text = "".join(
            b.text for b in (getattr(message, "content", None) or [])
            if getattr(b, "type", None) == "text")
        if not text.strip():
            raise LLMError(f"the reply has no text (stop_reason={stop})",
                           reason="empty")
        return LLMResponse(text, getattr(message, "model", None) or self.model,
                           False, tokens_in, tokens_out, stop or "end_turn")


def _translate_sdk_error(exc: Exception) -> LLMError | None:
    """An SDK exception as an LLMError; None when it is not an SDK error."""
    try:
        import anthropic
    except ImportError:
        return None
    if isinstance(exc, (anthropic.AuthenticationError, anthropic.PermissionDeniedError)):
        return LLMError("the API rejected the key (check ANTHROPIC_API_KEY)",
                        reason="auth")
    if isinstance(exc, anthropic.NotFoundError):
        return LLMError("the API does not know this model (check LLM_MODEL)",
                        reason="config")
    if isinstance(exc, anthropic.RateLimitError):
        return LLMError("rate limited by the API after retries", reason="api")
    if isinstance(exc, anthropic.APIStatusError):
        return LLMError(f"API error {exc.status_code}: {exc.message}", reason="api")
    if isinstance(exc, anthropic.APIConnectionError):
        return LLMError("could not reach the API", reason="api")
    if isinstance(exc, anthropic.APIError):
        return LLMError(f"API error: {exc.message}", reason="api")
    return None


def count_cache_files(cache_dir: str | Path | None = None) -> int:
    d = Path(cache_dir) if cache_dir else DEFAULT_CACHE_DIR
    return len(list(d.glob("*.json"))) if d.exists() else 0
