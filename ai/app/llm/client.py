"""Claude wrapper (PROJECT1_PLAN.md §5.6, §5.12, §5.13; story S2.3).

One request shape for every route: streamed (no HTTP timeouts on long outputs), structured output via
output_config.format, adaptive thinking with an explicit effort, cached system block, inference_geo pinned, and the
server-side refusal fallback ("default" routing) with the serving model recorded so a fallback is never silent.
"""

from __future__ import annotations

import time
from collections.abc import Callable
from dataclasses import dataclass, field
from typing import Any

import anthropic

from app.core.config import MODELS, Prices
from app.core.logging import get_logger

FALLBACK_BETA = "server-side-fallback-2026-07-01"
log = get_logger(__name__)


class LlmUnavailable(Exception):
    """Rate limits, overload, 5xx or network after the SDK's own retries. The caller's job may retry later."""


class LlmRequestError(Exception):
    """The request itself is wrong (400/401/403/404). Retrying won't help."""


@dataclass
class Budget:
    """Hard spending cap for one request: the dentist's credit hold in Laravel. None means no cap (admin/eval use).

    Every call after the first is made only if its worst case (all input at the cache-write price, the full max_tokens
    of output) still fits, so the total cost of a request never exceeds the cap.
    """

    limit_usd: float | None = None
    spent_usd: float = 0.0

    def fits(self, worst_usd: float) -> bool:
        return self.limit_usd is None or self.spent_usd + worst_usd <= self.limit_usd + 1e-9

    def remaining(self) -> float | None:
        return None if self.limit_usd is None else max(0.0, self.limit_usd - self.spent_usd)


def input_tokens_of(result: LlmResult) -> int:
    """Total prompt size of a call, cached or not."""
    u = result.usage
    return u["input_tokens"] + u["cache_read_tokens"] + u["cache_write_tokens"]


BATCH_DISCOUNT = 0.5  # Message Batches API: half the standard price on every token


@dataclass(frozen=True)
class LlmChoice:
    """The admin's model and effort for one route (Laravel sends it per request). None fields: the service defaults."""

    model: str | None = None
    effort: str | None = None


@dataclass
class LlmCall:
    system: str
    messages: list[dict[str, Any]]
    schema: dict[str, Any]
    effort: str
    max_tokens: int
    model: str | None = None  # None: the client's default model
    # Receives the output text as it streams (the consultant's live preview). Never logged.
    on_text: Callable[[str], None] | None = field(default=None, compare=False, repr=False)


@dataclass
class LlmResult:
    text: str | None  # the JSON text, or None on refusal
    content: list[Any]  # full response content, to send back unchanged in a repair turn
    stop_reason: str | None
    refusal_category: str | None
    model_requested: str
    model_served: str
    fallback_used: bool
    usage: dict[str, int]
    cost_usd: float
    latency_ms: int
    ttft_ms: int | None
    request_id: str | None
    attempts: int = 1
    effort: str = ""
    inference_geo: str = ""

    def meta(self) -> dict[str, Any]:
        return {
            "model_requested": self.model_requested,
            "model_served": self.model_served,
            "fallback_used": self.fallback_used,
            "effort": self.effort,
            "inference_geo": self.inference_geo,
            "stop_reason": self.stop_reason,
            "refusal_category": self.refusal_category,
            **self.usage,
            "cost_usd": round(self.cost_usd, 6),
            "latency_ms": self.latency_ms,
            "ttft_ms": self.ttft_ms,
            "anthropic_request_id": self.request_id,
            "attempts": self.attempts,
        }


@dataclass
class ClaudeClient:
    client: Any  # anthropic.Anthropic, or a test double with the same beta.messages.stream surface
    model: str
    inference_geo: str
    use_fallbacks: bool
    prices: Prices = field(default_factory=Prices)

    def prices_for(self, model: str | None = None) -> Prices:
        """The client's own prices for its default model; the catalog's for any other."""
        model = model or self.model
        if model == self.model:
            return self.prices
        spec = MODELS.get(model)
        if spec is None:
            raise LlmRequestError(f"unknown model {model}")
        return spec.prices

    def _fallbacks_for(self, model: str) -> bool:
        spec = MODELS.get(model)
        return self.use_fallbacks and (spec is None or spec.fallbacks)

    def run(self, call: LlmCall, budget: Budget | None = None) -> LlmResult:
        budget = budget if budget is not None else Budget()
        result = self._once(call, call.max_tokens)
        budget.spent_usd += result.cost_usd
        if result.stop_reason == "max_tokens":
            # One retry with 50% more room (§5.12); thinking counts towards max_tokens. Skipped when it could
            # exceed the budget: the truncated result then fails validation and the runner reports budget_exhausted.
            room = int(call.max_tokens * 1.5)
            if not budget.fits(self.worst_cost(input_tokens_of(result), room, call.model)):
                return result
            retry = self._once(call, room)
            budget.spent_usd += retry.cost_usd
            retry.attempts = 2
            # The row stands for both attempts: tokens and cost add up, so tokens × prices = cost holds per row.
            retry.usage = {k: retry.usage[k] + result.usage[k] for k in retry.usage}
            retry.cost_usd += result.cost_usd
            return retry
        return result

    def worst_cost(self, input_tokens: int, max_tokens: int, model: str | None = None) -> float:
        """Upper bound of one call: every input token at the highest input price, the full output allowance."""
        p = self.prices_for(model).for_prompt(input_tokens)
        usd = (input_tokens * max(p.input, p.cache_write_5m) + max_tokens * p.output) / 1_000_000
        return usd * (p.us_geo_multiplier if self.inference_geo == "us" else 1.0)

    def transcribe_page(
        self, png: bytes, system: str, effort: str = "low", max_tokens: int = 8000, model: str | None = None
    ) -> tuple[str, dict[str, Any]]:
        """Plain-text transcription of one page image (public sources only, never case documents: §5.6 kb_transcribe)."""
        model = model or self.model
        self.prices_for(model)  # unknown model → LlmRequestError before any call
        kwargs = self._transcribe_params(png, system, effort, max_tokens, model)
        if self._fallbacks_for(model):
            kwargs["betas"] = [FALLBACK_BETA]
            kwargs["fallbacks"] = "default"
        started = time.monotonic()
        try:
            with self.client.beta.messages.stream(**kwargs) as stream:
                message = stream.get_final_message()
        except (anthropic.RateLimitError, anthropic.InternalServerError, anthropic.APIConnectionError) as exc:
            raise LlmUnavailable(type(exc).__name__) from exc
        except anthropic.APIStatusError as exc:
            raise LlmRequestError(f"status {exc.status_code}") from exc
        if getattr(message, "stop_reason", None) == "refusal":
            raise LlmRequestError("transcription refused")
        usage = self._usage(message)
        text = "\n".join(b.text for b in message.content if getattr(b, "type", None) == "text")
        served = getattr(message, "model", model)
        meta = {
            "model_requested": model,
            "model_served": served,
            "effort": effort,
            **usage,
            "cost_usd": round(self._cost(usage, served, model), 6),
            "latency_ms": int((time.monotonic() - started) * 1000),
        }
        return text, meta

    def _transcribe_params(self, png: bytes, system: str, effort: str, max_tokens: int, model: str) -> dict[str, Any]:
        import base64

        return {
            "model": model,
            "max_tokens": max_tokens,
            "inference_geo": self.inference_geo,
            "output_config": {"effort": effort},
            "system": [{"type": "text", "text": system, "cache_control": {"type": "ephemeral"}}],
            "messages": [
                {
                    "role": "user",
                    "content": [
                        {"type": "image", "source": {"type": "base64", "media_type": "image/png", "data": base64.b64encode(png).decode()}},
                        {"type": "text", "text": "Transcribe this page."},
                    ],
                }
            ],
        }

    def submit_transcriptions(
        self, pngs: dict[str, bytes], system: str, effort: str = "low", max_tokens: int = 8000, model: str | None = None
    ) -> str:
        """Page transcriptions through the Message Batches API (50% off; usually done within the hour, at most 24 h).
        Public sources only, as transcribe_page. Batch requests can't ask for refusal fallbacks. Returns the batch id."""
        model = model or self.model
        self.prices_for(model)
        try:
            batch = self.client.messages.batches.create(
                requests=[
                    {"custom_id": cid, "params": self._transcribe_params(png, system, effort, max_tokens, model)}
                    for cid, png in pngs.items()
                ]
            )
        except (anthropic.RateLimitError, anthropic.InternalServerError, anthropic.APIConnectionError) as exc:
            raise LlmUnavailable(type(exc).__name__) from exc
        except anthropic.APIStatusError as exc:
            raise LlmRequestError(f"status {exc.status_code}") from exc
        return str(batch.id)

    def transcription_results(
        self, batch_id: str, effort: str = "low", model: str | None = None
    ) -> dict[str, tuple[str, dict[str, Any]]] | None:
        """None while the batch is still running; then custom_id → (text, meta) for each page that succeeded. Pages
        that errored, expired or were refused are left out: the caller transcribes those one by one."""
        model = model or self.model
        try:
            batch = self.client.messages.batches.retrieve(batch_id)
            if batch.processing_status != "ended":
                return None
            entries = list(self.client.messages.batches.results(batch_id))
        except anthropic.NotFoundError as exc:
            raise LlmRequestError("batch not found") from exc
        except (anthropic.RateLimitError, anthropic.InternalServerError, anthropic.APIConnectionError) as exc:
            raise LlmUnavailable(type(exc).__name__) from exc
        except anthropic.APIStatusError as exc:
            raise LlmRequestError(f"status {exc.status_code}") from exc
        out: dict[str, tuple[str, dict[str, Any]]] = {}
        for entry in entries:
            if entry.result.type != "succeeded":
                continue
            message = entry.result.message
            if getattr(message, "stop_reason", None) == "refusal":
                continue
            usage = self._usage(message)
            served = getattr(message, "model", model)
            text = "\n".join(b.text for b in message.content if getattr(b, "type", None) == "text")
            meta = {
                "model_requested": model,
                "model_served": served,
                "effort": effort,
                "batch": True,
                **usage,
                "cost_usd": round(self._cost(usage, served, model) * BATCH_DISCOUNT, 6),
                "latency_ms": None,
            }
            out[entry.custom_id] = (text, meta)
        return out

    def count_tokens(self, call: LlmCall) -> int:
        """Exact input size of a call (system + messages + output schema), for the bundle size guard."""
        try:
            counted = self.client.beta.messages.count_tokens(
                model=call.model or self.model,
                system=[{"type": "text", "text": call.system}],
                messages=call.messages,
                output_config={"format": {"type": "json_schema", "schema": call.schema}},
            )
        except (anthropic.RateLimitError, anthropic.InternalServerError, anthropic.APIConnectionError) as exc:
            raise LlmUnavailable(type(exc).__name__) from exc
        except anthropic.APIStatusError as exc:
            raise LlmRequestError(f"status {exc.status_code}") from exc
        return int(counted.input_tokens)

    def _once(self, call: LlmCall, max_tokens: int) -> LlmResult:
        model = call.model or self.model
        kwargs: dict[str, Any] = {
            "model": model,
            "max_tokens": max_tokens,
            "inference_geo": self.inference_geo,
            "output_config": {"effort": call.effort, "format": {"type": "json_schema", "schema": call.schema}},
            "system": [{"type": "text", "text": call.system, "cache_control": {"type": "ephemeral"}}],
            "messages": call.messages,
        }
        if self._fallbacks_for(model):
            kwargs["betas"] = [FALLBACK_BETA]
            kwargs["fallbacks"] = "default"

        started = time.monotonic()
        ttft: float | None = None
        try:
            with self.client.beta.messages.stream(**kwargs) as stream:
                for event in stream:
                    if getattr(event, "type", None) != "content_block_delta":
                        continue
                    if ttft is None:
                        ttft = time.monotonic()
                    delta = getattr(event, "delta", None)
                    if call.on_text is not None and getattr(delta, "type", None) == "text_delta":
                        call.on_text(str(getattr(delta, "text", "")))
                message = stream.get_final_message()
        except (anthropic.RateLimitError, anthropic.InternalServerError, anthropic.APIConnectionError) as exc:
            raise LlmUnavailable(type(exc).__name__) from exc
        except anthropic.APIStatusError as exc:
            if exc.status_code >= 500 or exc.status_code == 529:
                raise LlmUnavailable(f"status {exc.status_code}") from exc
            raise LlmRequestError(f"status {exc.status_code}") from exc

        latency_ms = int((time.monotonic() - started) * 1000)
        usage = self._usage(message)
        stop_reason = getattr(message, "stop_reason", None)
        refusal_category = None
        if stop_reason == "refusal":
            details = getattr(message, "stop_details", None)
            refusal_category = getattr(details, "category", None) or "unknown"
        text = None
        if stop_reason != "refusal":
            text = next((b.text for b in message.content if getattr(b, "type", None) == "text"), None)

        iterations = getattr(getattr(message, "usage", None), "iterations", None) or []
        fallback_used = any(getattr(it, "type", None) == "fallback_message" for it in iterations)
        served = getattr(message, "model", model)
        result = LlmResult(
            text=text,
            content=list(message.content),
            stop_reason=stop_reason,
            refusal_category=refusal_category,
            model_requested=model,
            model_served=served,
            fallback_used=fallback_used,
            usage=usage,
            cost_usd=self._cost(usage, served, model),
            latency_ms=latency_ms,
            ttft_ms=int((ttft - started) * 1000) if ttft else None,
            request_id=getattr(message, "_request_id", None),
            effort=call.effort,
            inference_geo=self.inference_geo,
        )
        # Metadata only: never the prompt, the sources or the answer.
        log.info(
            "llm_call",
            model_served=result.model_served,
            fallback_used=fallback_used,
            stop_reason=stop_reason,
            refusal_category=refusal_category,
            latency_ms=latency_ms,
            **usage,
        )
        return result

    @staticmethod
    def _usage(message: Any) -> dict[str, int]:
        u = getattr(message, "usage", None)
        return {
            "input_tokens": int(getattr(u, "input_tokens", 0) or 0),
            "output_tokens": int(getattr(u, "output_tokens", 0) or 0),
            "cache_read_tokens": int(getattr(u, "cache_read_input_tokens", 0) or 0),
            "cache_write_tokens": int(getattr(u, "cache_creation_input_tokens", 0) or 0),
        }

    def _cost(self, u: dict[str, int], served: str | None = None, requested: str | None = None) -> float:
        """Priced as the model that answered (a refusal fallback can differ from the one requested)."""
        model = served if served in MODELS or served == self.model else requested
        prompt = u["input_tokens"] + u["cache_read_tokens"] + u["cache_write_tokens"]
        p = self.prices_for(model).for_prompt(prompt)
        usd = (
            u["input_tokens"] * p.input
            + u["cache_write_tokens"] * p.cache_write_5m
            + u["cache_read_tokens"] * p.cache_read
            + u["output_tokens"] * p.output
        ) / 1_000_000
        return usd * (p.us_geo_multiplier if self.inference_geo == "us" else 1.0)
