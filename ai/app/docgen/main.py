"""docgen: the `APP_MODE=docgen` mode of the ai-svc image (DENTAL_CONSENT_PLAN.md §3.2, §11; contract §7).

Two stateless routes for Laravel on an internal-only network: read three fields from an examination sheet, and render
self-contained HTML to PDF. No database, no models, no Anthropic key. Heavy libraries (Pillow, numpy, Tesseract,
WeasyPrint) are imported on first use, never at start-up. Nothing is stored, and logs hold no request bodies and no
extracted values.

Status codes follow what Laravel's job expects: an image that can't be used is a 4xx (415 unsupported type, 413 too
large, 422 unreadable) and is not retried; 5xx and 504 are kept for real failures, which Laravel retries.
"""

from __future__ import annotations

import hmac
import time
from collections.abc import AsyncIterator, Awaitable, Callable
from contextlib import asynccontextmanager
from importlib import metadata
from typing import Annotated, Any, Literal

import anyio
from fastapi import Depends, FastAPI, File, Header, Request, UploadFile
from fastapi.responses import JSONResponse, Response
from pydantic import BaseModel, ConfigDict
from starlette.types import ASGIApp, Message, Receive, Scope, Send

from app.core.errors import ServiceError, register_error_handlers
from app.core.logging import configure_logging, get_logger
from app.docgen.config import DocgenSettings, get_docgen_settings

log = get_logger("docgen")

# Room for the multipart framing or the JSON envelope around the payload itself.
ENVELOPE_BYTES = 64 * 1024
# ImageRejected.reason → HTTP status.
IMAGE_STATUS = {"unsupported_type": 415, "too_large": 413, "unreadable": 422}


class RenderRequest(BaseModel):
    model_config = ConfigDict(extra="forbid")

    html: str
    # The HTML is self-contained, so there is nothing to resolve against (contract §7: always null).
    base_url: None = None
    # The archival variant (DC-D3), only once the bake-off confirms it; omitted means plain PDF.
    pdf_variant: Literal["pdf/a-3b"] | None = None


class _BodyTooLarge(Exception):
    pass


class BodyLimit:
    """Refuses request bodies over a per-path limit, by Content-Length and by counting what actually arrives."""

    def __init__(self, app: ASGIApp, limits: dict[str, int], default: int) -> None:
        self.app = app
        self.limits = limits
        self.default = default

    async def __call__(self, scope: Scope, receive: Receive, send: Send) -> None:
        if scope["type"] != "http":
            await self.app(scope, receive, send)
            return
        limit = self.limits.get(scope["path"], self.default)
        for name, value in scope.get("headers", []):
            if name == b"content-length" and value.isdigit() and int(value) > limit:
                await _too_large(send)
                return
        received = 0

        async def counted() -> Message:
            nonlocal received
            message = await receive()
            if message["type"] == "http.request":
                received += len(message.get("body", b""))
                if received > limit:
                    raise _BodyTooLarge
            return message

        try:
            await self.app(scope, counted, send)
        except _BodyTooLarge:
            await _too_large(send)


async def _too_large(send: Send) -> None:
    response = JSONResponse(
        status_code=413, content={"error": {"code": "too_large", "message": "request body too large", "retryable": False}}
    )
    await send({"type": "http.response.start", "status": 413, "headers": response.raw_headers})
    await send({"type": "http.response.body", "body": response.body})


def require_docgen_token(
    settings: Annotated[DocgenSettings, Depends(get_docgen_settings)],
    x_docgen_token: Annotated[str | None, Header()] = None,
) -> None:
    expected = settings.token.get_secret_value()
    if not expected:
        raise ServiceError(503, "not_configured", "DOCGEN_TOKEN is not set")
    if x_docgen_token is None or not hmac.compare_digest(x_docgen_token.encode(), expected.encode()):
        raise ServiceError(401, "unauthenticated", "invalid docgen token")


SettingsDep = Annotated[DocgenSettings, Depends(get_docgen_settings)]
Auth = Depends(require_docgen_token)


def tesseract_version() -> str | None:
    try:
        import pytesseract

        return str(pytesseract.get_tesseract_version())
    except Exception:
        return None


def weasyprint_version() -> str | None:
    try:
        return metadata.version("weasyprint")
    except metadata.PackageNotFoundError:
        return None


def _image_error(reason: str) -> ServiceError:
    return ServiceError(IMAGE_STATUS[reason], "image_invalid", "image rejected", extra={"reason": reason})


def create_docgen_app(settings: DocgenSettings | None = None) -> FastAPI:
    settings = settings or get_docgen_settings()
    settings.check_production_safety()
    configure_logging()

    @asynccontextmanager
    async def lifespan(app: FastAPI) -> AsyncIterator[None]:
        app.state.limiter = anyio.CapacityLimiter(settings.max_concurrent_jobs)
        app.state.versions = {"tesseract": tesseract_version(), "weasyprint": weasyprint_version()}
        yield

    app = FastAPI(title="DentLegal docgen", version="0.1.0", lifespan=lifespan, docs_url=None, redoc_url=None, openapi_url=None)
    app.dependency_overrides[get_docgen_settings] = lambda: settings
    register_error_handlers(app)
    app.add_middleware(
        BodyLimit,
        limits={"/ocr/fields": settings.max_image_bytes + ENVELOPE_BYTES, "/pdf/render": settings.max_html_bytes * 2 + ENVELOPE_BYTES},
        default=ENVELOPE_BYTES,
    )

    @app.middleware("http")
    async def access_log(request: Request, call_next: Callable[[Request], Awaitable[Response]]) -> Response:
        started = time.perf_counter()
        response = await call_next(request)
        # Route, status, size and time only: never the body, the HTML or a field value.
        log.info(
            "request",
            path=request.url.path,
            status=response.status_code,
            bytes_in=request.headers.get("content-length"),
            ms=round((time.perf_counter() - started) * 1000),
        )
        return response

    @app.exception_handler(Exception)
    async def unexpected(_: Request, exc: Exception) -> JSONResponse:
        log.error("unexpected_error", error_type=type(exc).__name__)
        return JSONResponse(status_code=500, content={"error": {"code": "internal", "message": "internal error", "retryable": True}})

    @app.get("/health")
    def health(request: Request) -> dict[str, Any]:
        versions = getattr(request.app.state, "versions", None) or {"tesseract": tesseract_version(), "weasyprint": weasyprint_version()}
        ok = bool(versions["tesseract"]) and bool(versions["weasyprint"])
        return {"status": "ok" if ok else "degraded", "mode": "docgen", **versions}

    @app.post("/ocr/fields", dependencies=[Auth])
    async def ocr_fields(request: Request, s: SettingsDep, image: Annotated[UploadFile, File()]) -> dict[str, Any]:
        data = await image.read(s.max_image_bytes + 1)
        if len(data) > s.max_image_bytes:
            raise _image_error("too_large")
        if not data:
            raise _image_error("unreadable")

        def work() -> dict[str, Any]:
            from app.docgen.image import ImageRejected
            from app.docgen.ocr import read_sheet

            try:
                return read_sheet(
                    data, languages=s.ocr_languages, threshold=s.uncertain_below, timeout=s.ocr_timeout_s, max_pixels=s.max_image_pixels
                )
            except ImageRejected as exc:
                raise _image_error(exc.reason) from None
            except RuntimeError as exc:
                # pytesseract raises RuntimeError("Tesseract process timeout") when it kills an overrunning read.
                if "timeout" in str(exc).lower():
                    raise ServiceError(504, "ocr_timeout", "OCR took too long", retryable=True) from None
                raise
            except OSError as exc:
                if type(exc).__name__ == "TesseractNotFoundError":
                    raise ServiceError(503, "ocr_unavailable", "Tesseract is not installed", retryable=True) from None
                raise

        result: dict[str, Any] = await anyio.to_thread.run_sync(work, limiter=request.app.state.limiter)
        return result

    @app.post("/pdf/render", dependencies=[Auth])
    async def pdf_render(request: Request, s: SettingsDep, body: RenderRequest) -> Response:
        if len(body.html.encode("utf-8")) > s.max_html_bytes:
            raise ServiceError(413, "too_large", "HTML too large")
        from app.docgen.pdf import RenderFailed, render

        def work() -> bytes:
            return render(
                body.html,
                timeout=s.render_timeout_s,
                max_pages=s.max_pdf_pages,
                max_pdf_bytes=s.max_pdf_bytes,
                pdf_variant=body.pdf_variant,
            )

        try:
            pdf = await anyio.to_thread.run_sync(work, limiter=request.app.state.limiter)
        except RenderFailed as exc:
            raise ServiceError(exc.status, exc.code, "render failed", retryable=exc.status in (500, 504)) from None
        return Response(content=pdf, media_type="application/pdf")

    return app


app = create_docgen_app()
