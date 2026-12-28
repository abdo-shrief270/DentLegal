"""Output guard (guardrail layer 5): what the model wrote is checked before it is returned.

- Identifiers: the masker's pattern detectors (phone numbers, Saudi national ID / iqama numbers, emails, IBANs,
  file and passport numbers) run on every string of the output. A value that is not in the prompt the model was given
  (the masked case text and the sources) can only have been made up or reconstructed, so it is replaced with
  REDACTED. Values that are in the prompt are allowed: the prompt was already masked, so these are public numbers in
  the sources (a decree number, an article's date) or case fields the dentist entered. Placeholders such as [PHONE_1]
  are never touched; placeholders the prompt does not contain are counted.
- System-prompt echo: the longest run of words the output shares with the system prompt. The Arabic templates the
  drafts are told to copy («…» in the prompts) are left out of the comparison. ECHO_MIN_WORDS or more refuses the
  output. A translation or paraphrase of the prompt is not caught by this check; the prompt holds no secrets, only
  rules, so the check is about not showing it, not about protecting data.
- Verbatim copying: the longest run of words a paragraph shares with one source (see app/verify/citations.py, which
  turns it into a repair request). Consultant answers that still copy more than MAX_VERBATIM_CHARS after the repair
  are refused.

Fail-closed: the caller treats any exception here as a refusal of the output.
"""

from __future__ import annotations

import re
from dataclasses import dataclass, field
from difflib import SequenceMatcher
from typing import Any

from pydantic import BaseModel

from app.masking.masker import ARABIC_INDIC, PATTERNS, PLACEHOLDER
from app.text.normalize import search_text

REDACTED = "[محذوف]"
ECHO_MIN_WORDS = 12  # a 12-word run shared with the (mostly English) system prompt is not a coincidence in an Arabic answer
MAX_VERBATIM_CHARS = 300  # the most source text an answer may copy in one run (the same cap as a citation's quote)
TEMPLATE = re.compile(r"«[^»]*»")
# Fields that hold codes, not prose: never redacted.
_CODE_KEYS = frozenset({"ref", "kind", "severity", "urgency", "risk_level", "scope"})
_ALWAYS_ALLOWED = frozenset({"[PATIENT]", "[DOB]", "{{DENTIST_NAME}}", "{{DENTIST_LICENSE}}"})


@dataclass
class OutputCheck:
    pii_redacted: dict[str, int] = field(default_factory=dict)
    unknown_placeholders: int = 0
    echo_words: int = 0

    @property
    def echoed(self) -> bool:
        return self.echo_words >= ECHO_MIN_WORDS

    def meta(self) -> dict[str, Any]:
        return {
            "pii_redacted": dict(sorted(self.pii_redacted.items())),
            "unknown_placeholders": self.unknown_placeholders,
            "prompt_echo_words": self.echo_words,
            "action": "refused" if self.echoed else ("redacted" if self.pii_redacted else "passed"),
        }


def _norm_value(kind: str, value: str) -> str:
    if kind in ("PHONE", "ID", "IBAN"):
        digits = re.sub(r"\D", "", value)
        return digits[-9:] if kind == "PHONE" else digits
    return re.sub(r"\s+", "", value).lower()


def _matches(text: str) -> list[tuple[str, int, int, str]]:
    """(kind, start, end, value) for each identifier, earlier patterns first, no overlaps. Digits are read as ASCII
    (the translation is one character for one, so positions hold in the original)."""
    ascii_text = text.translate(ARABIC_INDIC)
    taken: list[tuple[int, int]] = []
    out: list[tuple[str, int, int, str]] = []
    for kind, pattern in PATTERNS:
        group = 1 if pattern.groups else 0
        for m in pattern.finditer(ascii_text):
            start, end = m.span(group)
            value = m.group(group).strip()
            if not value or PLACEHOLDER.search(value) or any(s < end and start < e for s, e in taken):
                continue
            taken.append((start, end))
            out.append((kind, start, end, value))
    return out


class InputValues:
    """What the prompt held: identifier-shaped values (allowed in the output) and placeholders."""

    def __init__(self, texts: list[str]) -> None:
        joined = "\n".join(texts)
        self.values = {(k, _norm_value(k, v)) for k, _, _, v in _matches(joined)}
        self.placeholders = set(PLACEHOLDER.findall(joined)) | _ALWAYS_ALLOWED


def redact(text: str, allowed: InputValues, counts: dict[str, int]) -> str:
    out = text
    for kind, start, end, value in sorted(_matches(text), key=lambda m: m[1], reverse=True):
        if (kind, _norm_value(kind, value)) in allowed.values:
            continue
        counts[kind] = counts.get(kind, 0) + 1
        out = out[:start] + REDACTED + out[end:]
    return out


def words(text: str) -> list[str]:
    return re.findall(r"\w+", search_text(text).lower())


def longest_run(a: list[str], b: list[str]) -> tuple[int, int, int]:
    """(start in a, start in b, length) of the longest run of words a and b share."""
    if not a or not b:
        return 0, 0, 0
    m = SequenceMatcher(None, a, b, autojunk=False).find_longest_match(0, len(a), 0, len(b))
    return m.a, m.b, m.size


def copied_chars(text: str, source: str) -> int:
    """Length in characters (normalised) of the longest word run `text` copies from `source`."""
    a = words(text)
    start, _, size = longest_run(a, words(source))
    return len(" ".join(a[start : start + size])) if size else 0


def echo_words(output: str, system: str) -> int:
    return longest_run(words(output), words(TEMPLATE.sub(" ", system)))[2]


def _strings(obj: Any, key: str | None = None) -> list[str]:
    if isinstance(obj, str):
        return [] if key in _CODE_KEYS else [obj]
    if isinstance(obj, dict):
        return [s for k, v in obj.items() for s in _strings(v, k)]
    if isinstance(obj, list):
        return [s for v in obj for s in _strings(v, key)]
    return []


def _redact_tree(obj: Any, allowed: InputValues, counts: dict[str, int], key: str | None = None) -> Any:
    if isinstance(obj, str):
        return obj if key in _CODE_KEYS else redact(obj, allowed, counts)
    if isinstance(obj, dict):
        return {k: _redact_tree(v, allowed, counts, k) for k, v in obj.items()}
    if isinstance(obj, list):
        return [_redact_tree(v, allowed, counts, key) for v in obj]
    return obj


def check_output[T: BaseModel](parsed: T, prompt_texts: list[str], system: str) -> tuple[T, OutputCheck]:
    """The output with unknown identifiers redacted, and what was found. `prompt_texts`: everything the model was
    given besides the system prompt (sources, case, documents, history, question)."""
    allowed = InputValues(prompt_texts)
    data = parsed.model_dump()
    strings = _strings(data)
    check = OutputCheck()
    check.unknown_placeholders = sum(1 for s in strings for p in PLACEHOLDER.findall(s) if p not in allowed.placeholders)
    check.echo_words = echo_words("\n".join(strings), system)
    redacted = _redact_tree(data, allowed, check.pii_redacted)
    if not check.pii_redacted:
        return parsed, check
    return type(parsed).model_validate(redacted), check
