"""Read rate of docgen OCR on the synthetic sheet set, per condition and field (DENTAL_CONSENT_PLAN.md §7, C2.5).

    python scripts/ocr_report.py [--dir tests/fixtures/ocr_sheets] [--verbose]

A field counts as read when the value equals the truth exactly (a mobile normalised to `05XXXXXXXX`, an age as an
integer). Also reported: blank fields that came back empty (they must all be), silent errors (a wrong value not
flagged uncertain: the number that matters most), wrong check digits and malformed mobiles that were flagged, sheets
with only a date of birth whose age came back empty (it must), and leaks: the doctor's name, the birth date or the
clinic phone returned in any field (there must be none). Needs Tesseract with `ara` and `eng`.
"""

from __future__ import annotations

import argparse
import json
import sys
import time
from collections import defaultdict
from pathlib import Path
from typing import Any

AI = Path(__file__).resolve().parents[1]
sys.path.insert(0, str(AI))

from app.docgen import ocr_rules  # noqa: E402
from app.docgen.ocr import read_sheet  # noqa: E402

DEFAULT_DIR = AI / "tests" / "fixtures" / "ocr_sheets"
PRINTED = ("printed_ar", "printed_en", "mixed")


def evaluate(folder: Path) -> list[dict[str, Any]]:
    truth = json.loads((folder / "truth.json").read_text(encoding="utf-8"))["sheets"]
    rows = []
    for sheet in truth:
        started = time.perf_counter()
        got = read_sheet((folder / sheet["file"]).read_bytes())
        rows.append({"sheet": sheet, "got": got, "seconds": time.perf_counter() - started})
    return rows


def score(rows: list[dict[str, Any]]) -> dict[str, dict[str, dict[str, int]]]:
    """condition → field → counts."""
    table: dict[str, dict[str, dict[str, int]]] = defaultdict(lambda: defaultdict(lambda: defaultdict(int)))
    for row in rows:
        sheet, got = row["sheet"], row["got"]["fields"]
        for fname in ocr_rules.FIELDS:
            expected, result = sheet["fields"][fname], got[fname]
            c = table[sheet["condition"]][fname]
            if expected is None:
                c["blank"] += 1
                c["blank_null"] += result["value"] is None
                continue
            c["present"] += 1
            if result["value"] == expected["value"]:
                c["read"] += 1
                c["read_certain"] += not result["uncertain"]
            elif result["value"] is None:
                c["empty"] += 1
            else:
                c["wrong"] += 1
                c["silent"] += not result["uncertain"]
            if (fname == "national_id" and sheet["national_id_checksum_valid"] is False) or (
                fname == "mobile" and sheet["mobile_valid"] is False
            ):
                c["bad_check"] += 1
                c["bad_check_flagged"] += result["uncertain"]
        if sheet["age_on_sheet"] == "date_of_birth_only":
            c = table[sheet["condition"]]["age"]
            c["dob_only"] += 1
            c["dob_only_null"] += got["age"]["value"] is None
        table[sheet["condition"]]["full_name"]["leaks"] += leaks(sheet, got)
    return table


def leaks(sheet: dict[str, Any], fields: dict[str, Any]) -> int:
    """Fields whose value holds something printed on the sheet that is never returned (doctor, birth date, clinic)."""
    banned = [str(v) for v in sheet["not_returned"].values() if v]
    banned.append(sheet["not_returned"]["doctor"].removeprefix("Dr. ").removeprefix("د. "))  # the name without its title
    return sum(1 for f in fields.values() if f["value"] is not None and any(b in str(f["value"]) for b in banned))


def pct(a: int, b: int) -> str:
    return f"{a}/{b} ({100 * a / b:.0f}%)" if b else "—"


def report(rows: list[dict[str, Any]], verbose: bool = False) -> str:
    table = score(rows)
    lines = [
        "| Condition | Field | Read | Empty | Wrong (silent) | Blank → null | Bad check digit / malformed flagged | DOB only → no age |",
        "|---|---|---|---|---|---|---|---|",
    ]
    totals: dict[str, int] = defaultdict(int)
    for condition, fields in table.items():
        for fname in ocr_rules.FIELDS:
            c = fields[fname]
            for k, v in c.items():
                totals[k] += v
            lines.append(
                f"| {condition} | {fname} | {pct(c['read'], c['present'])} | {c['empty']} | {c['wrong']} ({c['silent']}) | "
                f"{pct(c['blank_null'], c['blank'])} | {pct(c['bad_check_flagged'], c['bad_check'])} | "
                f"{pct(c['dob_only_null'], c['dob_only'])} |"
            )
    by_condition = []
    for condition, fields in table.items():
        read = sum(fields[f]["read"] for f in ocr_rules.FIELDS)
        present = sum(fields[f]["present"] for f in ocr_rules.FIELDS)
        by_condition.append(f"{condition} {pct(read, present)}")
    printed = [table[c][f] for c in PRINTED if c in table for f in ocr_rules.FIELDS]
    seconds = [r["seconds"] for r in rows]
    lines += [
        "",
        "Per condition: " + "; ".join(by_condition),
        f"Printed (Arabic, English, mixed): {pct(sum(c['read'] for c in printed), sum(c['present'] for c in printed))}",
        f"All: read {pct(totals['read'], totals['present'])}, empty {totals['empty']}, wrong {totals['wrong']} "
        f"(silent {totals['silent']}), blank → null {pct(totals['blank_null'], totals['blank'])}, "
        f"bad check digit / malformed mobile flagged {pct(totals['bad_check_flagged'], totals['bad_check'])}, "
        f"DOB only → no age {pct(totals['dob_only_null'], totals['dob_only'])}, leaks {totals['leaks']}",
        f"Time per sheet: mean {sum(seconds) / len(seconds):.1f} s, max {max(seconds):.1f} s",
    ]
    if verbose:
        lines.append("")
        for row in rows:
            for fname in ocr_rules.FIELDS:
                expected = row["sheet"]["fields"][fname]
                result = row["got"]["fields"][fname]
                want = expected["value"] if expected else None
                if result["value"] != want:
                    lines.append(
                        f"{row['sheet']['file']} {fname}: want {want!r} got {result['value']!r} conf {result['confidence']} "
                        f"uncertain {result['uncertain']}"
                    )
    return "\n".join(lines)


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    parser.add_argument("--dir", type=Path, default=DEFAULT_DIR)
    parser.add_argument("--verbose", action="store_true", help="list every miss (synthetic values only)")
    args = parser.parse_args()
    print(report(evaluate(args.dir), args.verbose))


if __name__ == "__main__":
    main()
