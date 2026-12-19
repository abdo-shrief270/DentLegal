"""Run a render in a child process with a hard timeout (DENTAL_CONSENT_PLAN.md §8.4, §11).

WeasyPrint is synchronous and can't be interrupted, so each render runs in a process forked from a forkserver that
has WeasyPrint preloaded (it starts on the first render, not at start-up). A render that overruns is killed.
"""

from __future__ import annotations

import multiprocessing
from multiprocessing.connection import Connection
from typing import Any

_ctx: Any = None


class RenderFailed(Exception):
    def __init__(self, status: int, code: str) -> None:
        super().__init__(code)
        self.status = status
        self.code = code


def _context() -> Any:
    global _ctx
    if _ctx is None:
        ctx = multiprocessing.get_context("forkserver")
        ctx.set_forkserver_preload(["app.docgen.pdf_render"])
        _ctx = ctx
    return _ctx


def _child(conn: Connection, html: str, max_pages: int, pdf_variant: str | None) -> None:
    from app.docgen.pdf_render import ExternalResource, TooManyPages, render_pdf

    try:
        conn.send(("ok", render_pdf(html, max_pages=max_pages, pdf_variant=pdf_variant)))
    except ExternalResource:
        conn.send(("error", (422, "external_resource")))
    except TooManyPages:
        conn.send(("error", (422, "too_many_pages")))
    except BaseException:
        # No detail: the message of a failed render can quote the document.
        conn.send(("error", (500, "render_failed")))
    finally:
        conn.close()


def render(html: str, *, timeout: float, max_pages: int, max_pdf_bytes: int, pdf_variant: str | None = None) -> bytes:
    ctx = _context()
    receiver, sender = ctx.Pipe(duplex=False)
    proc = ctx.Process(target=_child, args=(sender, html, max_pages, pdf_variant), daemon=True)
    proc.start()
    sender.close()
    try:
        if not receiver.poll(timeout):
            raise RenderFailed(504, "render_timeout")
        try:
            status, payload = receiver.recv()
        except EOFError:
            raise RenderFailed(500, "render_failed") from None
    finally:
        if proc.is_alive():
            proc.kill()
        proc.join(5)
        receiver.close()
    if status != "ok":
        raise RenderFailed(*payload)
    if len(payload) > max_pdf_bytes:
        raise RenderFailed(413, "pdf_too_large")
    return bytes(payload)
