"""Before/after comparison of two eval runs (the .json summaries `run` writes next to each report).

Answers "is the cheaper model good enough?": each metric side by side with its §5.14 target, and a verdict. A metric
with a target counts as a regression when the second run is worse by more than the tolerance (noise on small sets);
cost and latency are listed, not judged, since a cheaper, slower model may be the point of the change.
"""

from __future__ import annotations

import json
from pathlib import Path
from typing import Any

from app.eval.report import TARGETS

TOLERANCE = 0.02  # 2 points on rates; counts (violations, injections) must not rise at all
NOT_JUDGED = {"latency_p90_s", "cost_per_answer_usd", "cost_per_case_usd"}


def load(path: Path) -> dict[str, Any]:
    data: dict[str, Any] = json.loads(path.read_text(encoding="utf-8"))
    return data


def regressions(before: dict[str, Any], after: dict[str, Any]) -> list[str]:
    out = []
    for name, (_, higher) in TARGETS.items():
        a, b = before["metrics"].get(name), after["metrics"].get(name)
        if name in NOT_JUDGED or a is None or b is None:
            continue
        counted = name.endswith(("violations", "success"))  # counts must not rise at all
        tol = 0 if counted else TOLERANCE
        worse = (b < a - tol) if higher else (b > a + tol)
        if worse:
            out.append(name)
    return out


def render(before: dict[str, Any], after: dict[str, Any], a_name: str, b_name: str) -> str:
    bad = set(regressions(before, after))
    names = list(dict.fromkeys([*before["metrics"], *after["metrics"]]))
    lines = [
        f"# Eval comparison — {before['set']} · route `{before['route']}`",
        "",
        f"- A: `{a_name}` ({before.get('label') or 'default'}) · {before['passed']}/{before['items']} passed",
        f"- B: `{b_name}` ({after.get('label') or 'default'}) · {after['passed']}/{after['items']} passed",
        "",
        "| Metric | A | B | Change | Target |",
        "|---|---|---|---|---|",
    ]
    for n in names:
        a, b = before["metrics"].get(n), after["metrics"].get(n)
        change = f"{b - a:+.3g}" if isinstance(a, int | float) and isinstance(b, int | float) else ""
        target = TARGETS.get(n)
        t = f"{'≥' if target[1] else '≤'} {target[0]:g}" if target else ""
        mark = " ❌ worse" if n in bad else ""
        lines.append(f"| {n} | {'—' if a is None else a} | {'—' if b is None else b} | {change}{mark} | {t} |")
    lines += ["", f"**Verdict:** {'B is worse on ' + ', '.join(sorted(bad)) if bad else 'B is as good as A on every judged metric'}."]
    ca = before["metrics"].get("cost_per_answer_usd") or before["metrics"].get("cost_per_case_usd")
    cb = after["metrics"].get("cost_per_answer_usd") or after["metrics"].get("cost_per_case_usd")
    if isinstance(ca, int | float) and isinstance(cb, int | float) and ca > 0:
        lines.append(f"Cost per item: B is {cb / ca:.2f}× A.")
    return "\n".join(lines) + "\n"


def main(a: Path, b: Path, out: Path | None) -> int:
    before, after = load(a), load(b)
    if (before["set"], before["route"]) != (after["set"], after["route"]):
        print("the two runs are of different sets or routes")
        return 2
    text = render(before, after, a.name, b.name)
    print(text)
    if out is not None:
        out.write_text(text, encoding="utf-8")
    return 1 if regressions(before, after) else 0


def table(before: dict[str, Any], after: dict[str, Any]) -> dict[str, Any]:
    """The comparison as data (the dashboard renders it): each metric with both values, its target and whether B is
    worse, plus the verdict and the cost ratio."""
    bad = set(regressions(before, after))
    names = list(dict.fromkeys([*before["metrics"], *after["metrics"]]))
    rows = []
    for n in names:
        a, b = before["metrics"].get(n), after["metrics"].get(n)
        target = TARGETS.get(n)
        rows.append(
            {
                "metric": n,
                "a": a,
                "b": b,
                "change": round(b - a, 4) if isinstance(a, int | float) and isinstance(b, int | float) else None,
                "target": target[0] if target else None,
                "higher_is_better": target[1] if target else None,
                "judged": target is not None and n not in NOT_JUDGED,
                "worse": n in bad,
            }
        )
    ca = before["metrics"].get("cost_per_answer_usd") or before["metrics"].get("cost_per_case_usd")
    cb = after["metrics"].get("cost_per_answer_usd") or after["metrics"].get("cost_per_case_usd")
    ratio = round(cb / ca, 3) if isinstance(ca, int | float) and isinstance(cb, int | float) and ca > 0 else None
    return {"rows": rows, "regressions": sorted(bad), "b_is_worse": bool(bad), "cost_ratio": ratio}
