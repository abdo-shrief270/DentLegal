"""The consultant route (PROJECT1_PLAN.md §5.5–5.9, story S2.5).

masked question → residual PII guard → query rewriting (a few rewordings, app/llm/rewrite.py) → hybrid retrieval over
the question and its rewordings together → refusal gate (no LLM call below τ_answer)
→ Claude (ConsultAnswer) → validation → citation verification → one repair call → answer with verified citations.
"""

from __future__ import annotations

from collections.abc import Callable
from dataclasses import dataclass, replace
from typing import Any

from app.core.config import Settings
from app.llm.client import Budget, ClaudeClient, LlmChoice
from app.llm.context import SourceEntry, build_sources, escape
from app.llm.partial import PartialText
from app.llm.prompts import (
    CASE_FOLLOWUP_PROMPT_VERSION,
    CASE_FOLLOWUP_SYSTEM,
    CONSULT_PROMPT_VERSION,
    CONSULT_SYSTEM,
    REFUSAL_TEXT,
    REWRITE_PROMPT_VERSION,
)
from app.llm.rewrite import QueryRewriter
from app.llm.runner import StructuredRunner
from app.llm.schemas import CONSULT_SCHEMA, SCHEMA_VERSION, ConsultAnswer
from app.masking.masker import Masker, PlaceholderState
from app.retrieval.hybrid import HybridRetriever, RetrievalResult, RetrievedChunk
from app.retrieval.repository import ChunkRepository
from app.verify.citations import Claim, Verification, verify


@dataclass(frozen=True)
class CaseContext:
    """A follow-up question on an analysed case: the case facts and the analysis, both masked, and the
    analysis's sources, which join what retrieval finds for the question."""

    facts: str
    analysis_summary: str
    source_chunk_ids: tuple[int, ...] = ()


ANSWER_INPUT_ESTIMATE = 15_000  # tokens of a consult prompt at most (sources + case + history), for the rewrite's budget reserve
CASE_SOURCES_KEPT = 5  # analysis sources added to the question's own; the prompt stays near a plain answer's size


@dataclass
class HistoryTurn:
    question: str  # masked
    answer: str  # masked plain text of the earlier answer


def sources_json(retrieval: RetrievalResult, manifest: dict[str, SourceEntry]) -> list[dict[str, Any]]:
    by_chunk = {e.chunk_id: e for e in manifest.values()}
    return [
        {
            "ref": by_chunk[rc.chunk.id].ref if rc.chunk.id in by_chunk else None,
            "chunk_id": rc.chunk.id,
            "label": rc.chunk.label,
            "law": rc.chunk.source_title,
            "rerank_score": round(rc.rerank_score, 4),
            "dense_rank": rc.dense_rank,
            "sparse_rank": rc.sparse_rank,
            "explicit": rc.explicit,
            "used_in_prompt": rc.chunk.id in by_chunk,
        }
        for rc in retrieval.chunks
    ]


def para_json(text: str, legal_claim: bool, check: Any) -> dict[str, Any]:
    return {
        "text": text,
        "legal_claim": legal_claim,
        "unsupported": check.unsupported,
        "article_mismatch": check.article_mismatch,
        "citations": [c.to_json() for c in check.citations],
    }


class ConsultService:
    def __init__(
        self, retriever: HybridRetriever, claude: ClaudeClient, masker: Masker, settings: Settings, repo: ChunkRepository | None = None
    ) -> None:
        self._retriever = retriever
        self._repo = repo  # needed for case follow-ups (the analysis's sources by id)
        self._runner = StructuredRunner(claude)
        self._claude = claude
        self._rewriter = QueryRewriter(claude, settings)
        self._masker = masker
        self._s = settings

    def answer(
        self,
        question: str,
        history: list[HistoryTurn],
        budget: Budget | None = None,
        llm: LlmChoice | None = None,
        on_preview: Callable[[str], None] | None = None,
        case: CaseContext | None = None,
    ) -> dict[str, Any]:
        """`on_preview`: receives the answer text written so far, a few times a second, while Claude writes it.
        `case`: answer a follow-up question about this case (its facts and analysis join the prompt)."""
        llm = llm or LlmChoice()
        # Laravel masks before calling; this is the residual guard (layer 7): nothing a detector knows can leave.
        case_texts = [case.facts, case.analysis_summary] if case else []
        texts = [question, *(t.question for t in history), *(t.answer for t in history), *case_texts]
        guarded = self._masker.mask(texts, state=PlaceholderState.continuing(texts))
        question = guarded.texts[0]
        n = len(history)
        history = [HistoryTurn(guarded.texts[1 + i], guarded.texts[1 + n + i]) for i in range(n)]
        if case is not None:
            case = CaseContext(guarded.texts[1 + 2 * n], guarded.texts[2 + 2 * n], case.source_chunk_ids)

        reserve = self._claude.worst_cost(ANSWER_INPUT_ESTIMATE, self._s.consult_max_tokens, llm.model)
        rewrite = self._rewriter.rewrite(question, [(t.question, t.answer) for t in history], budget, case.facts if case else None, reserve)
        # Dense scoring keeps each chunk's best similarity over all the queries; a cross-encoder scores against the
        # question and its first rewording (the standalone restatement), keeping the better: the dentist's own wording
        # isn't the only judge, and the slow reranker runs at most twice.
        rerank_query = [question, *rewrite.queries[:1]]
        retrieval = self._retriever.retrieve_many(
            [question, *rewrite.queries], rerank_query, self._s.retrieval.top_consult, scorer=self._s.retrieval.consult_scorer
        )
        if case is not None:
            retrieval = self._with_case_sources(retrieval, case)
        run: dict[str, Any] = {
            "run_type": "case_followup" if case else "consult",
            "prompt_version": CASE_FOLLOWUP_PROMPT_VERSION if case else CONSULT_PROMPT_VERSION,
            "schema_version": SCHEMA_VERSION,
            "retrieval": {
                **retrieval.params,
                "best_score": round(retrieval.best_score, 4),
                "explicit_refs": retrieval.explicit_refs,
                "query_variants": len(rewrite.queries),
            },
            "residual_pii": guarded.residual_pii,
            "rewrite_prompt_version": REWRITE_PROMPT_VERSION if rewrite.calls else None,
            "llm": list(rewrite.calls),
            "cost_usd": round(sum(float(c["cost_usd"]) for c in rewrite.calls), 6),
        }
        if not retrieval.answerable or not retrieval.chunks:
            return self._refusal("refused_retrieval", retrieval, {}, run)

        source_block, manifest = build_sources(retrieval.chunks)
        outcome = self._runner.run(
            system=CASE_FOLLOWUP_SYSTEM if case else CONSULT_SYSTEM,
            messages=[{"role": "user", "content": self._user_content(source_block, question, history, case)}],
            schema=CONSULT_SCHEMA,
            model=ConsultAnswer,
            effort=llm.effort or self._s.consult_effort,
            max_tokens=self._s.consult_max_tokens,
            verify=lambda a: verify([Claim(p.text, p.legal_claim, p.citations) for p in a.answer], dict(manifest)),
            budget=budget,
            llm_model=llm.model,
            preview=PartialText(on_preview) if on_preview else None,
        )
        run.update(
            llm=[*rewrite.calls, *outcome.calls],
            cost_usd=round(run["cost_usd"] + outcome.cost_usd, 6),
            repaired=outcome.repaired,
            repair_skipped=outcome.repair_skipped,
        )
        if outcome.refused or outcome.parsed is None or outcome.verification is None:
            run["refusal_category"] = outcome.refusal_category
            return self._refusal("refused_model", retrieval, manifest, run)

        run["citation_validity"] = round(outcome.verification.citation_validity, 4)
        return {
            "status": "needs_attention" if outcome.verification.needs_repair else "answered",
            "answer": self._answer_json(outcome.parsed, outcome.verification),
            "sources": sources_json(retrieval, manifest),
            "run": run,
        }

    def _with_case_sources(self, retrieval: RetrievalResult, case: CaseContext) -> RetrievalResult:
        """The question's own sources first, then up to CASE_SOURCES_KEPT of the analysis's. With case sources the
        question is answerable even when retrieval alone would refuse: it is about this case, not the law at large."""
        if self._repo is None or not case.source_chunk_ids:
            return retrieval
        seen = {rc.chunk.id for rc in retrieval.chunks}
        wanted = [cid for cid in case.source_chunk_ids if cid not in seen][:CASE_SOURCES_KEPT]
        rows = self._repo.fetch(wanted)
        extra = [RetrievedChunk(rows[cid], 0.0, None, None, False) for cid in wanted if cid in rows]
        if not extra:
            return retrieval
        return replace(retrieval, chunks=[*retrieval.chunks, *extra], answerable=True)

    @staticmethod
    def _user_content(
        source_block: str, question: str, history: list[HistoryTurn], case: CaseContext | None = None
    ) -> list[dict[str, str]]:
        parts = [{"type": "text", "text": f"<sources>\n{source_block}\n</sources>"}]
        if case is not None:
            case_block = f"<case>{escape(case.facts)}</case>\n<analysis>{escape(case.analysis_summary)}</analysis>"
            parts.append({"type": "text", "text": case_block})
        if history:
            turns = "\n".join(f"<turn><q>{escape(t.question)}</q><a>{escape(t.answer)}</a></turn>" for t in history[-3:])
            parts.append({"type": "text", "text": f"<history>\n{turns}\n</history>"})
        parts.append({"type": "text", "text": f"<question>{escape(question)}</question>"})
        return parts

    @staticmethod
    def _answer_json(answer: ConsultAnswer, v: Verification) -> dict[str, Any]:
        return {
            "answerable": answer.answerable,
            "paragraphs": [para_json(p.text, p.legal_claim, c) for p, c in zip(answer.answer, v.paragraphs, strict=True)],
            "suggest_lawyer": answer.suggest_lawyer or not answer.answerable,
            "follow_ups": answer.follow_ups,
            "flags": v.flags,
        }

    @staticmethod
    def _refusal(status: str, retrieval: RetrievalResult, manifest: dict[str, SourceEntry], run: dict[str, Any]) -> dict[str, Any]:
        return {
            "status": status,
            "answer": {
                "answerable": False,
                "paragraphs": [
                    {"text": REFUSAL_TEXT, "legal_claim": False, "unsupported": False, "article_mismatch": False, "citations": []}
                ],
                "suggest_lawyer": True,
                "follow_ups": [],
                "flags": [],
            },
            "sources": sources_json(retrieval, manifest),
            "run": run,
        }
