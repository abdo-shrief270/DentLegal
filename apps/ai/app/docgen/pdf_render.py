"""HTML → PDF with WeasyPrint (DENTAL_CONSENT_PLAN.md §8.4, DC-D2). Runs in a render subprocess (see `pdf.py`).

WeasyPrint shapes Arabic through HarfBuzz and lays out right-to-left and left-to-right text on one page. The HTML
must be self-contained: the only URLs it may use are `data:` URIs, and anything else stops the render. The bundled
fonts (`ai/fonts`, OFL) are offered as `font-family: Tajawal`, so a template needs no font files of its own.
"""

from __future__ import annotations

import base64
from functools import lru_cache
from pathlib import Path
from typing import Any

from weasyprint import CSS, HTML
from weasyprint.text.fonts import FontConfiguration
from weasyprint.urls import FatalURLFetchingError, URLFetcher

FONTS_DIR = Path(__file__).resolve().parents[2] / "fonts"
FONT_FACES = (("Tajawal", "normal", "Tajawal-Regular.ttf"), ("Tajawal", "bold", "Tajawal-Bold.ttf"))


class ExternalResource(Exception):
    """The HTML asked for something that is not a data: URI."""


class TooManyPages(Exception):
    pass


class DataOnlyFetcher(URLFetcher):  # type: ignore[misc]
    """Refuses every URL that is not a `data:` URI: docgen fetches nothing, from the network or the disk."""

    def __init__(self) -> None:
        super().__init__(allowed_protocols=("data",), allow_redirects=False, fail_on_errors=True, timeout=1)

    def fetch(self, url: str, headers: Any = None) -> Any:
        if not url.lower().startswith("data:"):
            raise ExternalResource("only data: URIs may be used")
        return super().fetch(url, headers)


@lru_cache(maxsize=1)
def font_css() -> str:
    faces = []
    for family, weight, filename in FONT_FACES:
        encoded = base64.b64encode((FONTS_DIR / filename).read_bytes()).decode("ascii")
        faces.append(f"@font-face {{ font-family: '{family}'; font-weight: {weight}; src: url(data:font/ttf;base64,{encoded}); }}")
    # A user stylesheet: the template's own CSS wins over this default.
    return "\n".join([*faces, "html { font-family: 'Tajawal', sans-serif; }"])


def render_pdf(html: str, *, max_pages: int, pdf_variant: str | None = None) -> bytes:
    fetcher = DataOnlyFetcher()
    font_config = FontConfiguration()
    fonts = CSS(string=font_css(), font_config=font_config, url_fetcher=fetcher)
    options: dict[str, Any] = {"stylesheets": [fonts], "font_config": font_config}
    if pdf_variant:
        options["pdf_variant"] = pdf_variant
    try:
        document = HTML(string=html, base_url=None, url_fetcher=fetcher).render(**options)
    except (Exception, FatalURLFetchingError) as exc:
        if _caused_by(exc, ExternalResource):
            raise ExternalResource("only data: URIs may be used") from None
        raise
    if len(document.pages) > max_pages:
        raise TooManyPages(f"{len(document.pages)} pages")
    pdf = document.write_pdf(**({"pdf_variant": pdf_variant} if pdf_variant else {}))
    if not isinstance(pdf, bytes):
        raise RuntimeError("WeasyPrint returned no PDF")
    return pdf


def _caused_by(exc: BaseException | None, kind: type[BaseException]) -> bool:
    seen = 0
    while exc is not None and seen < 10:
        if isinstance(exc, kind):
            return True
        exc = exc.__cause__ or exc.__context__
        seen += 1
    return False
