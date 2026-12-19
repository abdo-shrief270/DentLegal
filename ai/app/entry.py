"""Process entry point of the image: `uvicorn app.entry:app`. APP_MODE picks the app (DENTAL_CONSENT_PLAN.md §11).

- unset or `ai`: ai-svc, exactly as `app.main:app`;
- `docgen`: the docgen app, which loads no models and needs no database or Anthropic key. Only its own module is
  imported, so none of ai-svc's dependencies load in that mode.
"""

from __future__ import annotations

import os

_mode = os.environ.get("APP_MODE", "ai").strip().lower() or "ai"

if _mode == "docgen":
    from app.docgen.main import app
elif _mode == "ai":
    from app.main import app
else:
    raise RuntimeError(f"unknown APP_MODE {_mode!r}: expected 'ai' or 'docgen'")

__all__ = ["app"]
