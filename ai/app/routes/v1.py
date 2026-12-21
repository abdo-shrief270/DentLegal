"""Internal API for Laravel (PROJECT1_PLAN.md §4.5). Private network only, X-Service-Token on every call except health."""

from __future__ import annotations

import json
from collections.abc import Callable
from typing import Annotated, Any, Literal

from fastapi import APIRouter, Depends, File, Form, Request, UploadFile
from fastapi.responses import StreamingResponse
from pydantic import BaseModel, Field, field_validator
from starlette.concurrency import run_in_threadpool

from app.core.config import EFFORTS, MODELS, Effort
from app.core.container import Container
from app.core.errors import ServiceError
from app.core.security import require_service_token
from app.extract.documents import MAX_BYTES, extract_document
from app.extract.ocr import Ocr
from app.extract.pages import extract_pdf
from app.ingest.cards import looks_like_cards
from app.ingest.progress import Progress, VersionProgress
from app.ingest.service import SourceMeta, ingest, ingest_cards, png_bytes
from app.llm.case import CaseFacts, CaseService
from app.llm.client import Budget, LlmChoice, LlmRequestError, LlmUnavailable
from app.llm.consult import CaseContext, ConsultService, HistoryTurn
from app.llm.context import DocPage, DocumentEntry
from app.llm.prompts import TRANSCRIBE_SYSTEM
from app.llm.schemas import CaseAnalysis
from app.masking.masker import DentistIdentity, MaskingError, PlaceholderState
from app.retrieval.hybrid import HybridRetriever
from app.retrieval.repository import ChunkRepository
from app.routes.streaming import streamed

router = APIRouter(prefix="/v1")
Auth = Depends(require_service_token)


def container(request: Request) -> Container:
    c: Container = request.app.state.container
    return c


C = Annotated[Container, Depends(container)]


def _ocr(c: Container) -> Ocr:
    if c.ocr is None:
        raise ServiceError(503, "ocr_unavailable", "Tesseract is not installed")
    return c.ocr


async def _read_upload(file: UploadFile) -> bytes:
    data = await file.read(MAX_BYTES * 3 + 1)
    if len(data) > MAX_BYTES * 3:
        raise ServiceError(413, "file_too_large", "upload too large")
    return data


@router.get("/health")
def health(c: C) -> dict[str, Any]:
    db_ok = True
    try:
        with c.pool.connection() as conn:
            conn.execute("SELECT 1")
    except Exception:
        db_ok = False
    return {
        "status": "ok" if db_ok else "degraded",
        "db": db_ok,
        "models": {
            "embedder": c.embedder.name,
            "reranker": c.reranker.name,
            "ner": c.settings.ner,
            "ocr": c.ocr.name if c.ocr else None,
            "llm": c.settings.anthropic_model,
        },
    }


@router.get("/llm/models", dependencies=[Auth])
def llm_models(c: C) -> dict[str, Any]:
    """The models and effort levels this service accepts in `llm`, with the prices it charges them at."""
    return {
        "default_model": c.settings.anthropic_model,
        "inference_geo": c.settings.inference_geo,
        "efforts": list(EFFORTS),
        "models": [{"id": k, "label": v.label, "prices": v.prices.model_dump(exclude_none=True)} for k, v in MODELS.items()],
    }


class LlmIn(BaseModel):
    """The admin's choice for this route. Omitted: the service's defaults (AI_ANTHROPIC_MODEL, AI_*_EFFORT)."""

    model: str = Field(max_length=60)
    effort: Effort

    @field_validator("model")
    @classmethod
    def known_model(cls, v: str) -> str:
        if v not in MODELS:
            raise ValueError(f"unknown model; one of {', '.join(MODELS)}")
        return v

    def choice(self) -> LlmChoice:
        return LlmChoice(self.model, self.effort)


def _choice(llm: LlmIn | None) -> LlmChoice | None:
    return llm.choice() if llm else None


class DentistIn(BaseModel):
    name: str | None = Field(default=None, max_length=200)
    license_no: str | None = Field(default=None, max_length=60)


class MaskIn(BaseModel):
    texts: list[str] = Field(max_length=200)
    allowlist: list[str] = Field(default_factory=list, max_length=200)
    dentist: DentistIn | None = None
    placeholder_state: dict[str, Any] | None = None


@router.post("/mask", dependencies=[Auth])
def mask(body: MaskIn, c: C) -> dict[str, Any]:
    try:
        result = c.masker.mask(
            body.texts,
            body.allowlist,
            DentistIdentity(body.dentist.name, body.dentist.license_no) if body.dentist else None,
            PlaceholderState.from_dict(body.placeholder_state),
        )
    except MaskingError as exc:
        raise ServiceError(503, "masking_failed", str(exc), retryable=True) from exc
    return {
        "masked": result.texts,
        "entity_counts": result.entity_counts,
        "placeholder_state": result.state.to_dict(),
        "residual_pii": result.residual_pii,
    }


class RetrieveFilters(BaseModel):
    source_codes: list[str] | None = None


class RetrieveIn(BaseModel):
    query: str = Field(min_length=2, max_length=4000)
    top_k: int = Field(default=8, ge=1, le=30)
    filters: RetrieveFilters = Field(default_factory=RetrieveFilters)


@router.post("/retrieve", dependencies=[Auth])
def retrieve(body: RetrieveIn, c: C) -> dict[str, Any]:
    """Also used by the admin chunk preview. The query must already be masked."""
    with c.pool.connection() as conn:
        retriever = HybridRetriever(ChunkRepository(conn), c.embedder, c.reranker, c.settings.retrieval)
        result = retriever.retrieve(body.query, body.top_k, body.filters.source_codes)
    return {
        "answerable": result.answerable,
        "best_score": round(result.best_score, 4),
        "chunks": [
            {
                "chunk_id": rc.chunk.id,
                "label": rc.chunk.label,
                "law": rc.chunk.source_title,
                "text": rc.chunk.display_text,
                "rerank_score": round(rc.rerank_score, 4),
                "dense_rank": rc.dense_rank,
                "sparse_rank": rc.sparse_rank,
                "explicit": rc.explicit,
            }
            for rc in result.chunks
        ],
    }


class TurnIn(BaseModel):
    question: str = Field(max_length=2000)
    answer: str = Field(max_length=4000)


class CaseContextIn(BaseModel):
    facts: str = Field(min_length=1, max_length=8000)  # masked: the case title, procedure and facts
    analysis_summary: str = Field(max_length=4000)  # masked
    source_chunk_ids: list[int] = Field(default_factory=list, max_length=30)


class ConsultIn(BaseModel):
    question: str = Field(min_length=3, max_length=2000)
    history: list[TurnIn] = Field(default_factory=list, max_length=10)
    # Hard cap in USD for this request (the dentist's credit hold). Omitted: no cap.
    budget_usd: float | None = Field(default=None, gt=0, le=100)
    llm: LlmIn | None = None
    stream: bool = False  # send the answer text while it is written (NDJSON); see consult()
    case: CaseContextIn | None = None  # a follow-up question about an analysed case


@router.post("/consult", dependencies=[Auth], response_model=None)
async def consult(body: ConsultIn, c: C) -> dict[str, Any] | StreamingResponse:
    """Masked question (+ last turns) → answer with verified citations, sources and run metadata for ai_runs.

    With `stream: true` the answer text written so far is sent while Claude writes it, as NDJSON lines
    `{"type": "partial", "text"}`, then one `{"type": "result", "data"}` (the body the plain call returns) or
    `{"type": "error", "status", "error"}`. Until the first partial line nothing is sent, so a refusal at the
    retrieval gate or an error before Claude starts writing comes back as a plain JSON response, as without `stream`.
    """
    if not body.stream:
        return await run_in_threadpool(_consult, body, c, None)
    return await streamed(lambda emit: _consult(body, c, emit))


def _consult(body: ConsultIn, c: Container, on_preview: Callable[[str], None] | None) -> dict[str, Any]:
    try:
        with c.pool.connection() as conn:
            retriever = HybridRetriever(ChunkRepository(conn), c.embedder, c.reranker, c.settings.retrieval)
            service = ConsultService(retriever, c.claude, c.masker, c.settings, ChunkRepository(conn))
            history = [HistoryTurn(t.question, t.answer) for t in body.history[-3:]]
            case = CaseContext(body.case.facts, body.case.analysis_summary, tuple(body.case.source_chunk_ids)) if body.case else None
            return service.answer(body.question, history, Budget(body.budget_usd), _choice(body.llm), on_preview, case)
    except MaskingError as exc:
        raise ServiceError(503, "masking_failed", str(exc), retryable=True) from exc
    except LlmUnavailable as exc:
        raise ServiceError(503, "ai_unavailable", str(exc), retryable=True) from exc
    except LlmRequestError as exc:
        raise ServiceError(502, "ai_request_rejected", str(exc)) from exc


# --- cases ------------------------------------------------------------------------------------------------------------


ResponseType = Literal[
    "general",
    "statement",
    "report_statement",
    "investigation_statement",
    "court_memo",
    "conviction_appeal",
    "conviction_supreme_court",
    "violation_objection",
    "discipline_appeal",
    "discipline_supreme_court",
    "insurance_claim",
]


class CaseIn(BaseModel):
    case_type: str = Field(pattern=r"^(complaint|official_notice|sharia_board|preventive)$")
    claim_type: str = Field(pattern=r"^(compensation|disciplinary|unknown)$")
    authority: str = Field(max_length=200)
    complaint_no: str = Field(max_length=60)
    received_on: str = Field(max_length=10)
    title: str = Field(max_length=160)
    procedure: str = Field(max_length=200)
    procedure_date: str = Field(max_length=10)
    patient_code: str = Field(max_length=30)
    facts: str = Field(min_length=20, max_length=8000)  # masked


class PageIn(BaseModel):
    page_no: int = Field(ge=1, le=500)
    document_page_id: str = Field(max_length=64)
    text: str = Field(max_length=40_000)  # masked


class DocumentIn(BaseModel):
    document_id: str = Field(max_length=64)
    kind: str = Field(max_length=32)
    name: str = Field(max_length=200)
    ocr_confidence: float | None = Field(default=None, ge=0, le=1)
    pages: list[PageIn] = Field(max_length=50)


class AnalyzeIn(BaseModel):
    case: CaseIn
    documents: list[DocumentIn] = Field(max_length=15)
    budget_usd: float | None = Field(default=None, gt=0, le=100)
    llm: LlmIn | None = None


class DraftIn(AnalyzeIn):
    analysis: CaseAnalysis  # the `raw` analysis returned by /v1/case/analyze
    # Empty when the analysis found no relevant sources; legal claims in the draft are then flagged «غير مسند».
    source_chunk_ids: list[int] = Field(max_length=30)
    # The procedural stage the draft answers (app/llm/schemas.py RESPONSE_SECTIONS): «statement» is the إفادة.
    response_type: ResponseType = "general"


def _case_inputs(body: AnalyzeIn) -> tuple[CaseFacts, list[DocumentEntry]]:
    docs = [
        DocumentEntry(
            ref=f"D{i}",
            document_id=d.document_id,
            kind=d.kind,
            name=d.name,
            pages=tuple(DocPage(p.page_no, p.document_page_id, p.text) for p in sorted(d.pages, key=lambda p: p.page_no)),
            ocr_confidence=d.ocr_confidence,
        )
        for i, d in enumerate(body.documents, start=1)
    ]
    return CaseFacts(**body.case.model_dump()), docs


def _case_service(c: Container, conn: Any) -> CaseService:
    repo = ChunkRepository(conn)
    return CaseService(HybridRetriever(repo, c.embedder, c.reranker, c.settings.retrieval), repo, c.claude, c.masker, c.settings)


def _run_case(fn: Any) -> dict[str, Any]:
    try:
        result: dict[str, Any] = fn()
        return result
    except MaskingError as exc:
        raise ServiceError(503, "masking_failed", str(exc), retryable=True) from exc
    except LlmUnavailable as exc:
        raise ServiceError(503, "ai_unavailable", str(exc), retryable=True) from exc
    except LlmRequestError as exc:
        raise ServiceError(502, "ai_request_rejected", str(exc)) from exc


@router.post("/case/analyze", dependencies=[Auth])
def case_analyze(body: AnalyzeIn, c: C) -> dict[str, Any]:
    """Masked case bundle → analysis with verified citations; returns the source chunk ids for the draft call."""
    case, docs = _case_inputs(body)
    with c.pool.connection() as conn:
        return _run_case(lambda: _case_service(c, conn).analyze(case, docs, Budget(body.budget_usd), _choice(body.llm)))


@router.post("/case/draft", dependencies=[Auth])
def case_draft(body: DraftIn, c: C) -> dict[str, Any]:
    """Masked case bundle + analysis → formal draft (أولًا/ثانيًا/ثالثًا) with verified citations."""
    case, docs = _case_inputs(body)
    with c.pool.connection() as conn:
        budget, llm = Budget(body.budget_usd), _choice(body.llm)
        return _run_case(
            lambda: _case_service(c, conn).draft(case, docs, body.analysis, body.source_chunk_ids, budget, llm, body.response_type)
        )


# --- documents and knowledge sources ----------------------------------------------------------------------------------


class ExtractOptions(BaseModel):
    allowlist: list[str] = Field(default_factory=list, max_length=200)
    dentist: DentistIn | None = None
    placeholder_state: dict[str, Any] | None = None


def _options[T: BaseModel](raw: str | None, model: type[T]) -> T:
    try:
        return model.model_validate(json.loads(raw) if raw else {})
    except (ValueError, TypeError) as exc:
        raise ServiceError(422, "invalid_request", "invalid options") from exc


@router.post("/extract", dependencies=[Auth])
async def extract(c: C, file: Annotated[UploadFile, File()], options: Annotated[str | None, Form()] = None) -> dict[str, Any]:
    """A case document (PDF, JPEG, PNG) → masked text per page, OCR confidence, low-quality flags (S3.3)."""
    opts = _options(options, ExtractOptions)
    data = await _read_upload(file)
    ocr = _ocr(c)
    dentist = DentistIdentity(opts.dentist.name, opts.dentist.license_no) if opts.dentist else None
    try:
        return await run_in_threadpool(
            extract_document, data, ocr, c.masker, opts.allowlist, dentist, PlaceholderState.from_dict(opts.placeholder_state)
        )
    except MaskingError as exc:
        raise ServiceError(503, "masking_failed", str(exc), retryable=True) from exc


class IngestOptions(BaseModel):
    version_id: str = Field(max_length=64)
    source_code: str = Field(max_length=40)
    source_title: str = Field(max_length=200)
    version_label: str = Field(max_length=60)
    mode: str = Field(default="auto", pattern=r"^(auto|text_layer|ocr|llm_transcription)$")
    llm: LlmIn | None = None  # for pages that need a Claude transcription
    # Transcribe through the Message Batches API (50% off, minutes to hours). The first call submits the pages and
    # returns {"status": "batch_pending", "batch_id"}; Laravel calls again with the same file and that batch_id
    # until the batch has ended, then the source is ingested with the batch's transcriptions.
    batch: bool = False
    batch_id: str | None = Field(default=None, max_length=100, pattern=r"^[A-Za-z0-9_-]+$")


@router.post("/kb/ingest", dependencies=[Auth])
async def kb_ingest(c: C, file: Annotated[UploadFile, File()], options: Annotated[str, Form()]) -> dict[str, Any]:
    """A public source (PDF, or a knowledge-cards file) → chunks written for review (S1.3, S1.5). Long-running: called
    from a queued job."""
    opts = _options(options, IngestOptions)
    data = await _read_upload(file)
    if looks_like_cards(data):
        meta = SourceMeta(opts.version_id, opts.source_code, opts.source_title, opts.version_label)

        def run_cards() -> dict[str, Any]:
            with c.pool.connection() as conn:
                return ingest_cards(conn, meta, data, c.embedder, VersionProgress(c.pool, opts.version_id))

        report = await run_in_threadpool(run_cards)
        return {**report, "status": "ingested", "transcription": {"pages": 0, "batched_pages": 0, "cost_usd": 0.0}}
    if not data.startswith(b"%PDF-"):
        raise ServiceError(415, "unsupported_media_type", "sources must be PDF or a knowledge-cards file")
    ocr = _ocr(c)
    transcriptions: list[dict[str, Any]] = []
    effort = opts.llm.effort if opts.llm else c.settings.transcribe_effort
    model = opts.llm.model if opts.llm else None

    def transcribe(image: Any) -> str:
        text, meta = c.claude.transcribe_page(png_bytes(image), TRANSCRIBE_SYSTEM, effort=effort, model=model)
        transcriptions.append(meta)
        return text

    meta = SourceMeta(opts.version_id, opts.source_code, opts.source_title, opts.version_label)
    progress = VersionProgress(c.pool, opts.version_id)

    def run() -> dict[str, Any]:
        if opts.batch and opts.mode != "text_layer":
            return _ingest_batched(c, opts, meta, data, ocr, transcribe, transcriptions, effort, model, progress)
        with c.pool.connection() as conn:
            return ingest(conn, meta, data, opts.mode, ocr, c.embedder, transcribe, progress=progress)  # type: ignore[arg-type]

    def spent() -> dict[str, Any]:
        """The page calls billed so far, one row each in ai_runs (Laravel records them, on success and on error)."""
        return {"run_type": "kb_transcribe", "llm": transcriptions, "cost_usd": round(sum(t["cost_usd"] for t in transcriptions), 6)}

    try:
        report = await run_in_threadpool(run)
    except LlmUnavailable as exc:
        raise ServiceError(503, "ai_unavailable", str(exc), retryable=True, extra={"run": spent()}) from exc
    except LlmRequestError as exc:
        raise ServiceError(502, "ai_request_rejected", str(exc), extra={"run": spent()}) from exc
    if report.get("status") == "batch_pending":
        return report
    report["status"] = "ingested"
    report["transcription"] = {
        "pages": len(transcriptions),
        "batched_pages": sum(1 for t in transcriptions if t.get("batch")),
        "cost_usd": spent()["cost_usd"],
    }
    report["run"] = spent()
    return report


def _ingest_batched(
    c: Container,
    opts: IngestOptions,
    meta: SourceMeta,
    data: bytes,
    ocr: Ocr,
    transcribe: Callable[[Any], str],
    transcriptions: list[dict[str, Any]],
    effort: str,
    model: str | None,
    progress: Progress,
) -> dict[str, Any]:
    """Pages are matched to batch results by the order the extractor asks for transcriptions (p1, p2, ...): the
    same file and mode ask for the same pages in the same order."""
    mode: Any = opts.mode
    if opts.batch_id is None:
        pngs: dict[str, bytes] = {}

        def collect(image: Any) -> str:
            pngs[f"p{len(pngs) + 1}"] = png_bytes(image)
            return ""

        pages = extract_pdf(data, ocr, mode, collect, progress=progress)
        if pngs:
            batch_id = c.claude.submit_transcriptions(pngs, TRANSCRIBE_SYSTEM, effort=effort, model=model)
            progress("batch", 0, len(pngs))
            return {"status": "batch_pending", "batch_id": batch_id, "pages": len(pngs)}
        with c.pool.connection() as conn:  # nothing needed Claude: ingest the pages already read
            return ingest(conn, meta, data, mode, ocr, c.embedder, None, pages=pages, progress=progress)

    results = c.claude.transcription_results(opts.batch_id, effort=effort, model=model)
    if results is None:
        progress("batch", 0, 0)
        return {"status": "batch_pending", "batch_id": opts.batch_id}
    asked = 0

    def from_batch(image: Any) -> str:
        nonlocal asked
        asked += 1
        hit = results.get(f"p{asked}")
        if hit is None:  # errored, expired or refused in the batch: transcribe this page now, at the standard price
            return transcribe(image)
        transcriptions.append(hit[1])
        return hit[0]

    with c.pool.connection() as conn:
        return ingest(conn, meta, data, mode, ocr, c.embedder, from_batch, progress=progress)
