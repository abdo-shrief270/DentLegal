"""Draws the synthetic exam sheets in tools/demo/samples with docgen's OCR test-sheet painter (apps/ai/scripts).

One printed Arabic sheet per demo patient of review_demo.py (same invented name, ID, mobile, age and file number),
so scanning a sheet in the app, or the review_demo script, fills the patient form. Synthetic data only.

    apps/ai/.venv/bin/python tools/demo/make_samples.py
"""

from __future__ import annotations

import random
import sys
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
sys.path.insert(0, str(ROOT / "apps" / "ai" / "scripts"))
sys.path.insert(0, str(Path(__file__).resolve().parent))

import make_ocr_sheets as m
from review_demo import PATIENTS

OUT = Path(__file__).resolve().parent / "samples"


def main() -> None:
    rng = random.Random(20261220)
    for p in PATIENTS:
        if not p.get("sheet"):
            continue
        values = {
            k: p[k]
            for k in ("full_name", "national_id", "mobile", "age", "medical_file_no")
        }
        written = {k: (str(v) if v is not None else None) for k, v in values.items()}
        sheet = m.Sheet(
            "printed_ar",
            "ar",
            values,
            written,
            {"mobile": m.MOBILE_LABELS[0], "age": m.AGE_LABELS[0]},
            "د. طبيب تجريبي",
            None,
            False,
        )
        img = m.paint(sheet, rng)
        img.save(OUT / p["sheet"], optimize=True)
        print(OUT / p["sheet"])


if __name__ == "__main__":
    main()
