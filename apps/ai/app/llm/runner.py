"""Shared structured-output loop for every route (PROJECT1_PLAN.md §5.8, §5.9, §5.12).

call → Pydantic validation (one retry on failure) → citation verification → one repair call when the gate fails,
keeping whichever attempt verifies better. Refusals stop the loop; the caller decides what the user sees.

With a Budget, no call is made unless its worst case fits what is left: a repair that doesn't fit is skipped (the
unrepaired result stands), any other call that doesn't fit ends the run with 402 budget_exhausted.
"""

from __future__ import annotations

import json
from collections.abc import Callable
from dataclasses import dataclass, field
from typing import Any

from pydantic import BaseModel, ValidationError

from app.core.errors import ServiceError
from app.llm.client import Budget, ClaudeClient, LlmCall, LlmResult, input_tokens_of
from app.llm.partial import PartialText
from app.llm.prompts import REPAIR_INSTRUCTION
from app.verify.citations import Verification


@dataclass
class Outcome[T: BaseModel]:
    parsed: T | None
    verification: Verification | None
    calls: list[dict[str, Any]] = field(default_factory=list)
    refusal_category: str | None = None
    repaired: bool = False
    repair_skipped: bool = False

    @property
    def refused(self) -> bool:
        return self.refusal_category is not None

    @property
    def cost_usd(self) -> float:
        return round(sum(float(c["cost_usd"]) for c in self.calls), 6)


class StructuredRunner:
    def __init__(self, claude: ClaudeClient) -> None:
        self._claude = claude

    def run[T: BaseModel](
        self,
        *,
        system: str,
        messages: list[dict[str, Any]],
        schema: dict[str, Any],
        model: type[T],
        effort: str,
        max_tokens: int,
        verify: Callable[[T], Verification],
        labels: Callable[[T], list[str]] | None = None,
        budget: Budget | None = None,
        input_tokens: int | None = None,
        llm_model: str | None = None,
        preview: PartialText | None = None,
    ) -> Outcome[T]:
        """`input_tokens`: the counted prompt size when the caller has it; otherwise estimated from the text.
        `llm_model`: the Claude model for this route (None: the client's default).
        `preview`: fed the first call's output as it streams (not the repair, which would rewrite what was shown)."""
        budget = budget if budget is not None else Budget()
        outcome: Outcome[T] = Outcome(None, None)
        first = LlmCall(system, messages, schema, effort, max_tokens, llm_model, preview.feed if preview else None)
        estimate = input_tokens if input_tokens is not None else estimate_tokens(first)
        if not budget.fits(self._claude.worst_cost(estimate, max_tokens, llm_model)):
            raise self._exhausted(outcome, budget)
        result, parsed = self._call_and_parse(first, model, outcome, budget, preview=preview)
        if parsed is None:
            if result.stop_reason == "refusal":
                outcome.refusal_category = result.refusal_category or "unknown"
                return outcome
            if result.stop_reason == "max_tokens" and not budget.fits(
                self._claude.worst_cost(input_tokens_of(result), max_tokens, llm_model)
            ):
                raise self._exhausted(outcome, budget)
            raise ServiceError(
                502, "ai_invalid_output", "the model output did not match the schema after one retry", extra={"run": self._spent(outcome)}
            )

        verification = verify(parsed)
        outcome.parsed, outcome.verification = parsed, verification
        if not verification.needs_repair:
            return outcome

        # The repair prompt is the first prompt plus the answer being repaired plus the list of problems.
        repair_input = input_tokens_of(result) + result.usage["output_tokens"] + 2_000
        if not budget.fits(self._claude.worst_cost(repair_input, max_tokens, llm_model)):
            outcome.repair_skipped = True
            return outcome

        problems = verification.problems(labels(parsed) if labels else None)
        repair_messages = [
            *messages,
            {"role": "assistant", "content": result.content},  # sent back unchanged (thinking blocks included)
            {"role": "user", "content": REPAIR_INSTRUCTION.format(problems="\n".join(problems))},
        ]
        repair_call = LlmCall(system, repair_messages, schema, effort, max_tokens, llm_model)
        _, repaired = self._call_and_parse(repair_call, model, outcome, budget, repair=True)
        outcome.repaired = True
        if repaired is not None:
            repaired_verification = verify(repaired)
            if repaired_verification.citation_validity >= verification.citation_validity:
                outcome.parsed, outcome.verification = repaired, repaired_verification
        return outcome

    def _call_and_parse[T: BaseModel](
        self, call: LlmCall, model: type[T], outcome: Outcome[T], budget: Budget, repair: bool = False, preview: PartialText | None = None
    ) -> tuple[LlmResult, T | None]:
        last: LlmResult | None = None
        for _ in range(2):  # one retry on schema/validation failure
            if last is not None and not budget.fits(self._claude.worst_cost(input_tokens_of(last), call.max_tokens, call.model)):
                if repair:  # the unrepaired result stands
                    return last, None
                raise self._exhausted(outcome, budget)
            if preview is not None:
                preview.start()
            last = self._claude.run(call, budget)
            outcome.calls.append(last.meta())
            if last.text is None:
                return last, None
            try:
                return last, model.model_validate_json(last.text)
            except ValidationError:
                continue
        if last is None:  # pragma: no cover - the loop always runs
            raise ServiceError(500, "internal", "no model call was made")
        return last, None

    @staticmethod
    def _spent(outcome: Outcome[Any]) -> dict[str, Any]:
        return {"llm": outcome.calls, "cost_usd": outcome.cost_usd}

    def _exhausted(self, outcome: Outcome[Any], budget: Budget) -> ServiceError:
        return ServiceError(
            402,
            "budget_exhausted",
            f"the next call could exceed the budget (spent {budget.spent_usd:.4f} of {budget.limit_usd} USD)",
            extra={"run": self._spent(outcome)},
        )


def estimate_tokens(call: LlmCall) -> int:
    """Generous prompt-size estimate (≈2 characters per token, below what Arabic or English text averages)."""
    chars = len(call.system) + len(json.dumps(call.messages, ensure_ascii=False, default=str)) + len(json.dumps(call.schema))
    return chars // 2 + 500
