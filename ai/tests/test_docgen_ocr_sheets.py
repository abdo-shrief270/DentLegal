"""docgen OCR on the synthetic examination sheets (C2.5) with real Tesseract. Skipped if Tesseract is missing.

The acceptance target (DENTAL_CONSENT_PLAN.md §17.1) is on printed sheets: Arabic, English and mixed must read at
least 90% of their fields exactly, over the five fields of docs/dental-consent-api.md §9.3. On every sheet, in every
condition: a blank field comes back empty, a wrong read is never presented as certain, a wrong check digit or a
malformed mobile is flagged and returned as read, a sheet with only a date of birth gives no age, and the doctor's
name, the birth date and the clinic phone never come back.
`python scripts/ocr_report.py` prints the full table; `scripts/make_ocr_sheets.py` regenerates the set.
"""

from __future__ import annotations

import json
import re
import shutil
import subprocess
from pathlib import Path
from typing import Any

import pytest

from app.docgen import ocr_rules
from app.docgen.ocr import read_sheet

SHEETS = Path(__file__).parent / "fixtures" / "ocr_sheets"
PRINTED = ("printed_ar", "printed_en", "mixed")


def _has_tesseract_langs() -> bool:
    if shutil.which("tesseract") is None:
        return False
    out = subprocess.run(["tesseract", "--list-langs"], capture_output=True, text=True, check=False)  # noqa: S607
    return {"ara", "eng"} <= set((out.stdout + out.stderr).split())


pytestmark = pytest.mark.skipif(not _has_tesseract_langs(), reason="Tesseract with ara and eng is not installed")


@pytest.fixture(scope="module")
def results() -> list[tuple[dict[str, Any], dict[str, Any]]]:
    truth = json.loads((SHEETS / "truth.json").read_text(encoding="utf-8"))["sheets"]
    return [(sheet, read_sheet((SHEETS / sheet["file"]).read_bytes(), timeout=120)) for sheet in truth]


def test_the_set_is_small_and_covers_six_conditions_and_the_new_cases() -> None:
    truth = json.loads((SHEETS / "truth.json").read_text(encoding="utf-8"))["sheets"]
    assert {s["condition"] for s in truth} == {*PRINTED, "rotated", "low_light", "handwritten"}
    assert len(truth) == 30
    assert sum(p.stat().st_size for p in SHEETS.iterdir()) <= 2.5 * 1024 * 1024
    for sheet in truth:
        assert set(sheet["fields"]) == set(ocr_rules.FIELDS)
    on_sheet = [s["age_on_sheet"] for s in truth]
    assert on_sheet.count("blank") >= 6 and on_sheet.count("date_of_birth_only") >= 6
    assert sum(s["mobile_valid"] is False for s in truth) >= 6
    assert sum(s["arabic_digits"] for s in truth) >= 4


def test_printed_sheets_read_at_least_90_percent_of_fields(results: list[tuple[dict[str, Any], dict[str, Any]]]) -> None:
    read = present = 0
    for sheet, got in results:
        if sheet["condition"] not in PRINTED:
            continue
        for fname in ocr_rules.FIELDS:
            expected = sheet["fields"][fname]
            if expected is not None:
                present += 1
                read += got["fields"][fname]["value"] == expected["value"]
    assert present >= 60
    assert read / present >= 0.90, f"{read}/{present}"


def test_blank_fields_come_back_empty_never_invented(results: list[tuple[dict[str, Any], dict[str, Any]]]) -> None:
    blanks = 0
    for sheet, got in results:
        for fname in ocr_rules.FIELDS:
            if sheet["fields"][fname] is None:
                blanks += 1
                assert got["fields"][fname] == {"value": None, "confidence": 0.0, "uncertain": True, "box": None}, (sheet["file"], fname)
    assert blanks >= 20


def test_a_wrong_read_is_never_presented_as_certain(results: list[tuple[dict[str, Any], dict[str, Any]]]) -> None:
    for sheet, got in results:
        for fname in ocr_rules.FIELDS:
            expected, field = sheet["fields"][fname], got["fields"][fname]
            if field["value"] is not None and (expected is None or field["value"] != expected["value"]):
                assert field["uncertain"] is True, (sheet["file"], fname)
            if field["value"] is None:
                assert field["box"] is None and field["uncertain"] is True


def test_bad_check_digits_are_flagged_and_not_corrected(results: list[tuple[dict[str, Any], dict[str, Any]]]) -> None:
    checked = 0
    for sheet, got in results:
        field = got["fields"]["national_id"]
        if sheet["national_id_checksum_valid"] is False and field["value"] is not None:
            checked += 1
            assert field["uncertain"] is True
            if field["value"].isdigit() and len(field["value"]) == 10:
                assert not ocr_rules.saudi_id_checksum_ok(field["value"])
    assert checked >= 6


def test_boxes_point_at_the_value_on_the_oriented_image(results: list[tuple[dict[str, Any], dict[str, Any]]]) -> None:
    checked = 0
    for sheet, got in results:
        assert (got["width"], got["height"]) == (sheet["width"], sheet["height"])
        for fname in ocr_rules.FIELDS:
            expected, field = sheet["fields"][fname], got["fields"][fname]
            if expected is None or field["value"] != expected["value"]:
                continue
            x, y, w, h = expected["box"]
            box = field["box"]
            cx, cy = box["x"] + box["w"] / 2, box["y"] + box["h"] / 2
            assert x - 0.02 <= cx <= x + w + 0.02 and y - 0.02 <= cy <= y + h + 0.02, (sheet["file"], fname, box, expected["box"])
            checked += 1
    assert checked >= 40


def test_a_date_of_birth_never_becomes_an_age(results: list[tuple[dict[str, Any], dict[str, Any]]]) -> None:
    checked = 0
    for sheet, got in results:
        if sheet["age_on_sheet"] == "date_of_birth_only":
            checked += 1
            assert got["fields"]["age"] == {"value": None, "confidence": 0.0, "uncertain": True, "box": None}, sheet["file"]
    assert checked >= 6


def test_mobiles_are_normalised_and_malformed_ones_flagged(results: list[tuple[dict[str, Any], dict[str, Any]]]) -> None:
    normalised = flagged = 0
    for sheet, got in results:
        field = got["fields"]["mobile"]
        if field["value"] is not None and not field["uncertain"]:
            assert re.fullmatch(r"05\d{8}", field["value"]), (sheet["file"], field["value"])
            normalised += field["value"] == sheet["fields"]["mobile"]["value"] != sheet["fields"]["mobile"]["written"]
        if sheet["mobile_valid"] is False and field["value"] is not None:
            flagged += 1
            assert field["uncertain"] is True, sheet["file"]
    assert normalised >= 6 and flagged >= 6


def test_an_age_is_an_integer_when_certain(results: list[tuple[dict[str, Any], dict[str, Any]]]) -> None:
    certain = 0
    for sheet, got in results:
        field = got["fields"]["age"]
        if field["value"] is not None and not field["uncertain"]:
            certain += 1
            assert isinstance(field["value"], int) and 0 <= field["value"] <= 120, sheet["file"]
    assert certain >= 12


def test_the_doctor_the_birth_date_and_the_clinic_phone_never_come_back(results: list[tuple[dict[str, Any], dict[str, Any]]]) -> None:
    for sheet, got in results:
        banned = [str(v) for v in sheet["not_returned"].values() if v]
        banned.append(sheet["not_returned"]["doctor"].removeprefix("Dr. ").removeprefix("د. "))
        for fname, field in got["fields"].items():
            if field["value"] is not None:
                assert not any(b in str(field["value"]) for b in banned), (sheet["file"], fname)
