"""NDJSON streaming for routes that preview their output while Claude writes it (the consultant).

The work runs in a worker thread and reports through `emit`. Nothing is sent until the first preview: a result or
an error that comes first is returned or raised as a plain response, so callers handle those exactly as without
streaming. After the first line the status is 200, so a later error travels as an `error` line.
"""

from __future__ import annotations

import asyncio
import json
from collections.abc import AsyncIterator, Callable
from typing import Any

from fastapi.responses import StreamingResponse

from app.core.errors import ServiceError
from app.core.logging import get_logger

log = get_logger(__name__)

Work = Callable[[Callable[[str], None]], dict[str, Any]]


async def streamed(work: Work) -> dict[str, Any] | StreamingResponse:
    loop = asyncio.get_running_loop()
    events: asyncio.Queue[tuple[str, Any]] = asyncio.Queue()

    def emit(text: str) -> None:
        loop.call_soon_threadsafe(events.put_nowait, ("partial", text))

    def run() -> None:
        try:
            outcome: tuple[str, Any] = ("result", work(emit))
        except ServiceError as exc:
            outcome = ("error", exc)
        except Exception as exc:  # reported to the caller as internal, logged without content
            log.error("stream_work_failed", error=type(exc).__name__)
            outcome = ("error", ServiceError(500, "internal", type(exc).__name__))
        loop.call_soon_threadsafe(events.put_nowait, outcome)

    loop.run_in_executor(None, run)
    kind, value = await events.get()
    if kind == "result":
        result: dict[str, Any] = value
        return result
    if kind == "error":
        raise value

    async def lines() -> AsyncIterator[bytes]:
        yield _line({"type": "partial", "text": value})
        while True:
            kind, item = await events.get()
            if kind == "partial":
                yield _line({"type": "partial", "text": item})
                continue
            if kind == "result":
                yield _line({"type": "result", "data": item})
            else:
                err: ServiceError = item
                error = {"code": err.code, "message": err.message, "retryable": err.retryable, **err.extra}
                yield _line({"type": "error", "status": err.status, "error": error})
            return

    return StreamingResponse(lines(), media_type="application/x-ndjson")


def _line(obj: dict[str, Any]) -> bytes:
    return (json.dumps(obj, ensure_ascii=False) + "\n").encode()
