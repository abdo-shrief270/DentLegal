"""Query rewriting for the consultant: one short Claude call turns the dentist's question, however it is worded, into a
few search queries in the vocabulary of the regulations. Retrieval searches all of them together (rank fusion), so a
question worded differently from the regulation text still finds it.

The question reaching here is already masked. Any failure (no budget, model unavailable, refusal, bad output) returns
no variants, and retrieval runs on the question alone as before.
"""

from __future__ import annotations

import json
import logging
from dataclasses import dataclass, field
from typing import Any

from app.core.config import Settings
from app.llm.client import Budget, ClaudeClient, LlmCall, LlmRequestError, LlmUnavailable
from app.llm.context import escape
from app.llm.prompts import REWRITE_SYSTEM

log = logging.getLogger(__name__)

REWRITE_SCHEMA: dict[str, Any] = {
    "type": "object",
    "additionalProperties": False,
    "required": ["queries"],
    "properties": {"queries": {"type": "array", "items": {"type": "string"}}},
}
REWRITE_INPUT_TOKENS = 3000  # worst-case estimate for the budget check: the prompt is the question plus up to 3 turns
MAX_QUERY_CHARS = 300
CASE_FACTS_CHARS = 600


@dataclass
class Rewrite:
    queries: list[str] = field(default_factory=list)
    calls: list[dict[str, Any]] = field(default_factory=list)  # the call's metadata, for ai_runs and the cost


class QueryRewriter:
    def __init__(self, claude: ClaudeClient, settings: Settings) -> None:
        self._claude = claude
        self._s = settings

    def rewrite(
        self,
        question: str,
        history: list[tuple[str, str]],
        budget: Budget | None = None,
        case_facts: str | None = None,
        reserve_usd: float = 0.0,
    ) -> Rewrite:
        """Up to `consult_query_variants` search queries for `question`, none of them equal to it. Skipped unless the
        budget covers this call plus `reserve_usd` (the answer's worst case): rewriting never costs the dentist an answer."""
        n = self._s.consult_query_variants
        if n <= 0:
            return Rewrite()
        model = self._s.rewrite_model
        max_tokens = self._s.rewrite_max_tokens
        if budget is not None and not budget.fits(self._claude.worst_cost(REWRITE_INPUT_TOKENS, max_tokens, model) + reserve_usd):
            return Rewrite()
        parts = []
        if case_facts:
            parts.append(f"<case>{escape(case_facts[:CASE_FACTS_CHARS])}</case>")
        if history:
            turns = "\n".join(f"<turn><q>{escape(q)}</q><a>{escape(a)}</a></turn>" for q, a in history[-3:])
            parts.append(f"<history>\n{turns}\n</history>")
        parts.append(f"<question>{escape(question)}</question>\nWrite {n} search queries.")
        call = LlmCall(
            REWRITE_SYSTEM, [{"role": "user", "content": "\n".join(parts)}], REWRITE_SCHEMA, self._s.rewrite_effort, max_tokens, model
        )
        try:
            result = self._claude.run(call, budget)
        except (LlmUnavailable, LlmRequestError) as exc:
            log.warning("query rewrite skipped: %s", exc)
            return Rewrite()
        calls = [result.meta()]
        try:
            raw = json.loads(result.text or "")["queries"]
        except (ValueError, KeyError, TypeError):
            return Rewrite(calls=calls)
        return Rewrite(_clean(raw, question, n), calls)


def _clean(raw: Any, question: str, n: int) -> list[str]:
    seen = {" ".join(question.split())}
    out: list[str] = []
    for q in raw if isinstance(raw, list) else []:
        if not isinstance(q, str):
            continue
        q = " ".join(q.split())[:MAX_QUERY_CHARS]
        if q and q not in seen:
            seen.add(q)
            out.append(q)
    return out[:n]
