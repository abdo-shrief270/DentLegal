"""docgen HTTP contract (docs/dental-consent-api.md §7, "docgen (internal only)") and its safety rails.

Laravel's job maps the status codes: 4xx on /ocr/fields (413, 415, 422) means "unreadable image, don't retry";
5xx and timeouts are retried. So a bad image must never come back as a 5xx.
"""

from __future__ import annotations

import ctypes
import io
import json
import logging
import os
import shutil
import subprocess
import sys
from collections.abc import Iterator
from pathlib import Path

import pypdfium2 as pdfium
import pypdfium2.raw as pdfium_raw
import pytest
from fastapi.testclient import TestClient
from PIL import Image

from app.docgen.config import DocgenSettings
from app.docgen.main import create_docgen_app

AI = Path(__file__).parents[1]
SHEETS = Path(__file__).parent / "fixtures" / "ocr_sheets"
TOKEN = "t" * 40
AUTH = {"X-Docgen-Token": TOKEN}
HAS_TESSERACT = shutil.which("tesseract") is not None


def make_client(**overrides: object) -> TestClient:
    settings = DocgenSettings(**{"env": "testing", "token": TOKEN, **overrides})
    return TestClient(create_docgen_app(settings))


@pytest.fixture
def client() -> Iterator[TestClient]:
    with make_client() as c:
        yield c


def png_bytes(size: tuple[int, int] = (60, 40)) -> bytes:
    buf = io.BytesIO()
    Image.new("RGB", size, "white").save(buf, "PNG")
    return buf.getvalue()


# --- mode, start-up and auth -------------------------------------------------------------------------------------


def test_health_reports_the_mode_and_needs_no_token(client: TestClient) -> None:
    body = client.get("/health").json()
    assert body["mode"] == "docgen" and set(body) == {"status", "mode", "tesseract", "weasyprint"}
    assert body["weasyprint"]
    if HAS_TESSERACT:
        assert body["status"] == "ok" and body["tesseract"].startswith("5")


def test_production_refuses_to_start_without_a_strong_token() -> None:
    for token in ("", "short", "change-me" + "x" * 40):
        with pytest.raises(RuntimeError, match="DOCGEN_TOKEN"):
            create_docgen_app(DocgenSettings(env="production", token=token))
    create_docgen_app(DocgenSettings(env="production", token="p" * 40))


def test_env_defaults_to_production() -> None:
    assert DocgenSettings.model_fields["env"].default == "production"


@pytest.mark.parametrize("headers", [{}, {"X-Docgen-Token": "wrong"}, {"X-Service-Token": TOKEN}])
def test_routes_need_the_docgen_token(client: TestClient, headers: dict[str, str]) -> None:
    assert client.post("/pdf/render", json={"html": "<p>x</p>"}, headers=headers).status_code == 401
    assert client.post("/ocr/fields", files={"image": ("s.png", png_bytes(), "image/png")}, headers=headers).status_code == 401


def test_without_a_configured_token_nothing_is_served() -> None:
    with make_client(token="") as c:
        assert c.post("/pdf/render", json={"html": "<p>x</p>"}, headers={"X-Docgen-Token": ""}).status_code == 503


def run_python(code: str, **env: str) -> subprocess.CompletedProcess[str]:
    return subprocess.run(  # noqa: S603
        [sys.executable, "-c", code], cwd=AI, capture_output=True, text=True, timeout=120, env={**os.environ, **env}, check=False
    )


def test_docgen_imports_nothing_heavy_and_needs_no_ai_settings() -> None:
    heavy = ["weasyprint", "pytesseract", "numpy", "PIL", "anthropic", "psycopg", "rapidfuzz", "torch", "FlagEmbedding", "camel_tools"]
    code = (
        "import sys, json\nfrom app.entry import app\n"
        f"print(json.dumps({{'title': app.title, 'loaded': [m for m in {heavy!r} if m in sys.modules]}}))"
    )
    env = {"APP_MODE": "docgen", "DOCGEN_ENV": "production", "DOCGEN_TOKEN": "p" * 40, "ANTHROPIC_API_KEY": "", "AI_DATABASE_URL": ""}
    result = run_python(code, **env)
    assert result.returncode == 0, result.stderr
    assert json.loads(result.stdout.strip().splitlines()[-1]) == {"title": "DentLegal docgen", "loaded": []}


def test_default_mode_is_the_ai_service_and_unknown_modes_fail() -> None:
    ai = run_python("from app.entry import app; print(app.title)", APP_MODE="", AI_ENV="testing")
    assert ai.returncode == 0, ai.stderr
    assert ai.stdout.strip().splitlines()[-1] == "DentLegal ai-svc"
    bad = run_python("import app.entry", APP_MODE="something")
    assert bad.returncode != 0 and "unknown APP_MODE" in bad.stderr


# --- /ocr/fields: images that can't be used are 4xx ---------------------------------------------------------------


def image_error(response: object) -> tuple[int, str | None]:
    status = response.status_code  # type: ignore[attr-defined]
    body = response.json()  # type: ignore[attr-defined]
    return status, body["error"].get("reason")


def test_unsupported_types_are_415(client: TestClient) -> None:
    buf = io.BytesIO()
    Image.new("RGB", (20, 20)).save(buf, "GIF")
    for name, data, ctype in (
        ("s.gif", buf.getvalue(), "image/gif"),
        ("s.pdf", b"%PDF-1.7\n...", "application/pdf"),
        ("s.png", b"not an image at all", "image/png"),
    ):
        r = client.post("/ocr/fields", files={"image": (name, data, ctype)}, headers=AUTH)
        assert image_error(r) == (415, "unsupported_type")


def test_broken_or_empty_images_are_422(client: TestClient) -> None:
    for data in (png_bytes()[:70], b""):
        r = client.post("/ocr/fields", files={"image": ("s.png", data, "image/png")}, headers=AUTH)
        assert image_error(r) == (422, "unreadable")


def test_missing_image_field_is_422(client: TestClient) -> None:
    r = client.post("/ocr/fields", files={"photo": ("s.png", png_bytes(), "image/png")}, headers=AUTH)
    assert r.status_code == 422 and r.json()["error"]["code"] == "invalid_request"


def test_too_large_images_are_413() -> None:
    with make_client(max_image_bytes=2_000) as c:
        r = c.post("/ocr/fields", files={"image": ("s.png", png_bytes((400, 400)) + b"\0" * 1_500, "image/png")}, headers=AUTH)
        assert r.status_code == 413
    # Far over the limit: refused by the body guard before the multipart is parsed.
    with make_client(max_image_bytes=1_000) as c:
        r = c.post("/ocr/fields", files={"image": ("s.png", b"\x89PNG" + b"\0" * 200_000, "image/png")}, headers=AUTH)
        assert r.status_code == 413 and r.json()["error"]["code"] == "too_large"
    with make_client(max_image_pixels=1_000) as c:
        r = c.post("/ocr/fields", files={"image": ("s.png", png_bytes((100, 100)), "image/png")}, headers=AUTH)
        assert image_error(r) == (413, "too_large")


@pytest.mark.skipif(not HAS_TESSERACT, reason="Tesseract is not installed")
def test_ocr_response_has_exactly_the_contract_shape(client: TestClient, caplog: pytest.LogCaptureFixture) -> None:
    truth = {s["file"]: s for s in json.loads((SHEETS / "truth.json").read_text(encoding="utf-8"))["sheets"]}
    sheet = truth["printed_en_1.png"]
    with caplog.at_level(logging.INFO):
        r = client.post("/ocr/fields", files={"image": ("sheet.png", (SHEETS / sheet["file"]).read_bytes(), "image/png")}, headers=AUTH)
    assert r.status_code == 200
    body = r.json()
    assert set(body) == {"width", "height", "fields"} and (body["width"], body["height"]) == (sheet["width"], sheet["height"])
    assert set(body["fields"]) == {"full_name", "national_id", "mobile", "age", "medical_file_no"}
    for f in body["fields"].values():
        assert set(f) == {"value", "confidence", "uncertain", "box"}
        assert 0.0 <= f["confidence"] <= 1.0 and isinstance(f["uncertain"], bool)
        assert f["box"] is None or set(f["box"]) == {"x", "y", "w", "h"}
    assert body["fields"]["full_name"]["value"] == sheet["fields"]["full_name"]["value"]
    assert body["fields"]["mobile"]["value"] == sheet["fields"]["mobile"]["value"]
    assert body["fields"]["age"]["value"] == sheet["fields"]["age"]["value"] and isinstance(body["fields"]["age"]["value"], int)
    # The request is logged, the values are not.
    assert "/ocr/fields" in caplog.text
    for value in (sheet["fields"]["full_name"]["value"], sheet["fields"]["national_id"]["value"], sheet["fields"]["mobile"]["value"]):
        assert value.split()[0] not in caplog.text


# --- /pdf/render ---------------------------------------------------------------------------------------------------

BILINGUAL = """<!doctype html><html><head><style>
@page { size: A4; margin: 20mm; @bottom-center { content: "صفحة " counter(page) " / " counter(pages); } }
.ar { direction: rtl; } b { font-weight: bold; }
</style></head><body>
<p class="ar">إقرار بالموافقة على العلاج: <b>خلع ضرس العقل</b> رقم 27.</p>
<p>Consent to treatment: <b>wisdom tooth extraction</b>, tooth 27.</p>
<img src="data:image/png;base64,iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==">
</body></html>"""


def pdf_fonts_and_text(pdf: bytes) -> tuple[set[str], str]:
    doc = pdfium.PdfDocument(pdf)
    fonts: set[str] = set()
    text = []
    for page in doc:
        tp = page.get_textpage()
        text.append(tp.get_text_range())
        for i in range(tp.count_chars()):
            buf = ctypes.create_string_buffer(256)
            pdfium_raw.FPDFText_GetFontInfo(tp.raw, i, buf, 256, ctypes.byref(ctypes.c_int()))
            fonts.add(buf.value.decode().split("+")[-1])
    return fonts - {""}, "\n".join(text)  # generated characters (line breaks) have no font


def test_render_returns_a_pdf_with_both_languages_and_the_bundled_fonts(client: TestClient, caplog: pytest.LogCaptureFixture) -> None:
    with caplog.at_level(logging.INFO):
        r = client.post("/pdf/render", json={"html": BILINGUAL, "base_url": None}, headers=AUTH)
    assert r.status_code == 200 and r.headers["content-type"] == "application/pdf"
    assert r.content.startswith(b"%PDF-")
    fonts, text = pdf_fonts_and_text(r.content)
    assert fonts == {"Tajawal", "Tajawal-Bold"}
    assert "خلع ضرس العقل" in text and "wisdom tooth extraction" in text and "صفحة 1 / 1" in text
    assert "wisdom" not in caplog.text and "ضرس" not in caplog.text


@pytest.mark.parametrize(
    "html",
    [
        '<img src="http://169.254.169.254/latest/meta-data">',
        '<img src="file:///etc/passwd">',
        '<link rel="stylesheet" href="https://example.com/x.css"><p>x</p>',
        "<style>@import url('file:///etc/hosts');</style><p>x</p>",
        "<style>@font-face { font-family: X; src: url(https://example.com/x.ttf); }</style><p style='font-family: X'>x</p>",
    ],
)
def test_render_never_fetches_anything(client: TestClient, html: str) -> None:
    r = client.post("/pdf/render", json={"html": html}, headers=AUTH)
    assert r.status_code == 422 and r.json()["error"]["code"] == "external_resource"


def test_render_guards() -> None:
    with make_client(max_html_bytes=1_000, max_pdf_pages=1) as c:
        assert c.post("/pdf/render", json={"html": "<p>x</p>" * 200}, headers=AUTH).status_code == 413
        pages = '<p style="page-break-after: always">a</p><p>b</p>'
        r = c.post("/pdf/render", json={"html": pages}, headers=AUTH)
        assert r.status_code == 422 and r.json()["error"]["code"] == "too_many_pages"
        r = c.post("/pdf/render", json={"html": "<p>x</p>", "base_url": "https://example.com/"}, headers=AUTH)
        assert r.status_code == 422
    with make_client(render_timeout_s=0.001) as c:
        r = c.post("/pdf/render", json={"html": "<p>x</p>"}, headers=AUTH)
        assert r.status_code == 504 and r.json()["error"]["code"] == "render_timeout"
