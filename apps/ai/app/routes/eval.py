"""Eval runs for the admin dashboard (PROJECT1_PLAN.md §5.14): the same runners as `python -m app.eval`, on the
service's loaded models and database. Laravel queues the run, keeps the result and shows it; this route only runs it.

Runs that call Claude (`consult`, `case`) must carry `max_cost_usd`, the cap the admin approved: the run never spends
more (each item's request budget is what is left of it) and skips the remaining items once it is used up.
"""

from __future__ import annotations

import json
from collections.abc import Callable
from dataclasses import asdict
from typing import Any, Literal

from fastapi import APIRouter, Depends
from fastapi.responses import StreamingResponse
from pydantic import BaseModel, Field, model_validator

from app.core.errors import ServiceError
from app.core.security import require_service_token
from app.eval import compare, datasets, report, runners
from app.llm.case import CaseService
from app.llm.client import LlmChoice
from app.llm.consult import ConsultService
from app.retrieval.hybrid import HybridRetriever
from app.retrieval.repository import ChunkRepository
from app.routes.streaming import streamed
from app.routes.v1 import C, LlmIn

router = APIRouter(prefix="/v1/eval", dependencies=[Depends(require_service_token)])

ROUTES_FOR_KIND = {"consult": ["retrieve", "consult"], "case": ["case"], "pii": ["pii"]}
PAID_ROUTES = {"consult", "case"}


@router.get("/sets")
def sets() -> dict[str, Any]:
    """The datasets shipped with the service, the routes each fits, and the §5.14 targets the dashboard shows."""
    out = []
    for name in datasets.names():
        ds = datasets.load(name)
        out.append({"name": name, "kind": ds.kind, "verified": ds.verified, "items": len(ds.items), "routes": ROUTES_FOR_KIND[ds.kind]})
    return {
        "sets": out,
        "targets": {k: {"target": t, "higher_is_better": h} for k, (t, h) in report.TARGETS.items()},
        "tolerance": compare.TOLERANCE,
    }


class GoldIn(BaseModel):
    source: str = Field(pattern=r"^[A-Z][A-Z0-9_]*$", max_length=20)
    article: int | None = Field(default=None, ge=1, le=999)
    paragraph: str | None = Field(default=None, max_length=20)


class ItemIn(BaseModel):
    """An inline consultant item (the dashboard's «أسئلة التقييم», synthetic only)."""

    id: str = Field(max_length=40)
    question: str = Field(min_length=5, max_length=1000)
    answerable: bool
    gold: list[GoldIn] = Field(default_factory=list, max_length=5)
    topic: str = Field(default="", max_length=60)


class RunIn(BaseModel):
    set: str | None = Field(default=None, pattern=r"^[a-z0-9_]+$", max_length=60)
    items: list[ItemIn] | None = Field(default=None, min_length=1, max_length=300)
    name: str = Field(default="feedback", pattern=r"^[a-z0-9_]+$", max_length=60)  # the inline set's name
    route: Literal["retrieve", "consult", "case", "pii"]
    llm: LlmIn | None = None
    limit: int | None = Field(default=None, ge=1, le=500)
    max_cost_usd: float | None = Field(default=None, gt=0, le=200)

    @model_validator(mode="after")
    def one_source_and_a_cap(self) -> RunIn:
        if (self.set is None) == (self.items is None):
            raise ValueError("send either set or items")
        if self.route in PAID_ROUTES and self.max_cost_usd is None:
            raise ValueError(f"route {self.route} calls Claude: max_cost_usd is required")
        return self


@router.post("/run", response_model=None)
async def run(body: RunIn, c: C) -> dict[str, Any] | StreamingResponse:
    """Runs one dataset through one route. NDJSON: `partial` lines whose text is `{"done", "total", "cost_usd"}`, then `result`
    with `summary` (what `compare` reads), per-item `items`, `notes` and the markdown `report`."""
    return await streamed(lambda emit: _run(body, c, emit))


def _dataset(body: RunIn) -> datasets.Dataset:
    if body.items is not None:
        return datasets.parse(body.name, {"kind": "consult", "verified": False, "items": [i.model_dump() for i in body.items]})
    try:
        return datasets.load(body.set or "")
    except FileNotFoundError as exc:
        raise ServiceError(404, "eval_set_not_found", f"no dataset {body.set}") from exc


def _run(body: RunIn, c: Any, emit: Callable[[str], None]) -> dict[str, Any]:
    dataset = _dataset(body)
    if body.route not in ROUTES_FOR_KIND[dataset.kind]:
        raise ServiceError(422, "eval_route_mismatch", f"route {body.route} does not fit a {dataset.kind} dataset")
    items = dataset.items[: body.limit] if body.limit else dataset.items
    s = c.settings
    cap = runners.CostCap(body.max_cost_usd)

    def progress(done: int, total: int) -> None:
        # The spend so far rides along, so Laravel still records what a run cost if it fails part way.
        emit(json.dumps({"done": done, "total": total, "cost_usd": round(cap.spent_usd, 6)}))

    llm = body.llm.choice() if body.llm else LlmChoice()
    model = llm.model or s.anthropic_model
    effort = llm.effort or (s.consult_effort if body.route == "consult" else s.analysis_effort)
    notes = [f"models: embedder `{c.embedder.name}`, reranker `{c.reranker.name}`, NER `{s.ner}`"]
    if body.route == "pii":
        result = runners.run_pii(items, c.masker, ner_enabled=s.ner == "camel", progress=progress)
    else:
        with c.pool.connection() as conn:
            repo = ChunkRepository(conn)
            retriever = HybridRetriever(repo, c.embedder, c.reranker, s.retrieval)
            if body.route == "retrieve":
                result = runners.run_retrieve(items, retriever, s.retrieval.top_consult, progress)
            elif body.route == "consult":
                notes.append(f"model `{model}`, effort `{effort}`, cap {body.max_cost_usd} USD")
                result = runners.run_consult(items, ConsultService(retriever, c.claude, c.masker, s), llm, cap, progress)
            else:
                notes.append(f"model `{model}`, effort `{effort}`, cap {body.max_cost_usd} USD")
                result = runners.run_case(items, CaseService(retriever, repo, c.claude, c.masker, s), llm, cap, progress)
    label = f"{model.removeprefix('claude-')}-{effort}" if body.route in PAID_ROUTES else ""
    return {
        "summary": report.summary(dataset, result, label),
        "verified": dataset.verified,
        "model": model if body.route in PAID_ROUTES else None,
        "effort": effort if body.route in PAID_ROUTES else None,
        "items": [asdict(i) for i in result.items],
        "notes": notes,
        "report": report.render(dataset, result, notes),
    }


class CompareIn(BaseModel):
    before: dict[str, Any]
    after: dict[str, Any]

    @model_validator(mode="after")
    def same_set_and_route(self) -> CompareIn:
        for side in (self.before, self.after):
            if not isinstance(side.get("metrics"), dict):
                raise ValueError("each side needs the run's summary with its metrics")
        if (self.before.get("set"), self.before.get("route")) != (self.after.get("set"), self.after.get("route")):
            raise ValueError("the two runs are of different sets or routes")
        return self


@router.post("/compare")
def compare_runs(body: CompareIn) -> dict[str, Any]:
    """Two runs' summaries → each metric side by side, the regressions of B against A, and the cost ratio."""
    return compare.table(body.before, body.after)
