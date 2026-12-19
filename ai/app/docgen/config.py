"""docgen settings (DENTAL_CONSENT_PLAN.md §3.2, §11). Environment variables with the DOCGEN_ prefix.

docgen needs no database, no model and no Anthropic key, so none of ai-svc's settings are read here.
"""

from __future__ import annotations

from functools import lru_cache
from typing import Literal

from pydantic import SecretStr
from pydantic_settings import BaseSettings, SettingsConfigDict

MB = 1024 * 1024


class DocgenSettings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="DOCGEN_", extra="ignore")

    # Fail closed: without DOCGEN_ENV the service assumes production and wants a strong token.
    env: Literal["local", "testing", "staging", "production"] = "production"
    token: SecretStr = SecretStr("")

    # Examination sheet (contract §7: JPEG, PNG or WebP, ≤ 10 MB; the app sends a long edge of 2,400 px).
    max_image_bytes: int = 10 * MB
    max_image_pixels: int = 40_000_000
    ocr_languages: str = "ara+eng"
    ocr_timeout_s: float = 30.0
    # A field whose mean word confidence is below this is returned with `uncertain: true`.
    uncertain_below: float = 0.80

    # PDF rendering (plan §8.4): self-contained HTML in, PDF out.
    max_html_bytes: int = 15 * MB
    max_pdf_bytes: int = 30 * MB
    max_pdf_pages: int = 60
    render_timeout_s: float = 45.0
    # Concurrent OCR reads and renders per worker; the container has 768 MB (plan R11).
    max_concurrent_jobs: int = 2

    def is_test_like(self) -> bool:
        return self.env in ("local", "testing")

    def check_production_safety(self) -> None:
        """Refuse to start outside local/testing without a strong shared token."""
        if self.is_test_like():
            return
        value = self.token.get_secret_value()
        if len(value) < 32 or "change-me" in value:
            raise RuntimeError(f"unsafe configuration for {self.env}: DOCGEN_TOKEN missing, a placeholder, or shorter than 32 characters")


@lru_cache
def get_docgen_settings() -> DocgenSettings:
    return DocgenSettings()
