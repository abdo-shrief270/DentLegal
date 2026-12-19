"""Read the patient's name, national ID, mobile, age and file number from an examination sheet (DENTAL_CONSENT_PLAN.md
§7, C2.2; docs/dental-consent-api.md §9.3).

Tesseract (`ara+eng`, TSV with word boxes and confidences) on the cleaned image, then the label-anchor rules in
`ocr_rules`. Nothing is guessed: a field without a label, or a label without words beside or below it, comes back
empty; a doubtful read comes back as read with `uncertain: true`. No value is corrected and no model is involved.
The only rewriting is of form, never of content: Arabic-Indic digits become Western ones, and a valid Saudi mobile in
any of its written forms becomes `05XXXXXXXX`. A birth date is never read and an age is never computed.
"""

from __future__ import annotations

import os
import re
from collections.abc import Callable
from dataclasses import dataclass, field, replace
from statistics import median
from typing import Any

from PIL import Image, ImageOps
from rapidfuzz import fuzz

from app.docgen import ocr_rules as R

# One thread per Tesseract process. Its OpenMP threads spin-wait, and on a busy shared CPU a page that takes half a
# second alone can then take a minute; parallel requests are bounded by the app's limiter instead.
os.environ.setdefault("OMP_THREAD_LIMIT", "1")
from app.docgen.image import Prepared, decode, prepare


@dataclass(frozen=True)
class Word:
    text: str
    conf: float  # 0..100
    left: int
    top: int
    width: int
    height: int
    line: int  # index into the line list
    norm: str = ""

    @property
    def right(self) -> int:
        return self.left + self.width

    @property
    def centre_x(self) -> float:
        # Tesseract's boxes for Arabic words can overlap their neighbours; the centre still orders them.
        return self.left + self.width / 2

    @property
    def bottom(self) -> int:
        return self.top + self.height


@dataclass
class Line:
    words: list[Word] = field(default_factory=list)  # left to right

    @property
    def height(self) -> float:
        return float(median(w.height for w in self.words)) if self.words else 0.0

    @property
    def centre_y(self) -> float:
        return float(median((w.top + w.bottom) / 2 for w in self.words)) if self.words else 0.0


@dataclass(frozen=True)
class Anchor:
    field: str
    line: int
    start: int  # word indices in the line, inclusive
    end: int
    rtl: bool  # an Arabic label: the value is to its left

    def words(self, lines: list[Line]) -> list[Word]:
        return lines[self.line].words[self.start : self.end + 1]


@dataclass(frozen=True)
class FieldResult:
    value: str | int | None  # `age` is an int when it reads as whole years; otherwise as read
    confidence: float
    uncertain: bool
    box: dict[str, float] | None

    def as_dict(self) -> dict[str, Any]:
        return {"value": self.value, "confidence": self.confidence, "uncertain": self.uncertain, "box": self.box}


EMPTY = FieldResult(value=None, confidence=0.0, uncertain=True, box=None)


def run_tesseract(binary: Image.Image, languages: str, timeout: float) -> list[Line]:
    import pytesseract  # imported on first use: docgen starts without it

    data = pytesseract.image_to_data(
        binary, lang=languages, config="--psm 6 --dpi 300", output_type=pytesseract.Output.DICT, timeout=timeout
    )
    return lines_from_tsv(data)


def lines_from_tsv(data: dict[str, list[Any]]) -> list[Line]:
    """Tesseract's TSV (as a dict of columns) → lines of words, top to bottom, each left to right."""
    grouped: dict[tuple[int, int, int], list[dict[str, Any]]] = {}
    for i, raw in enumerate(data["text"]):
        text = R.BIDI_MARKS.sub("", str(raw)).strip()
        conf = float(data["conf"][i])
        if not text or conf < 0:
            continue
        key = (int(data["block_num"][i]), int(data["par_num"][i]), int(data["line_num"][i]))
        grouped.setdefault(key, []).append(
            {
                "text": text,
                "conf": conf,
                "left": int(data["left"][i]),
                "top": int(data["top"][i]),
                "width": int(data["width"][i]),
                "height": int(data["height"][i]),
            }
        )
    rows = sorted(grouped.values(), key=lambda ws: median(w["top"] + w["height"] / 2 for w in ws))
    lines: list[Line] = []
    for idx, ws in enumerate(rows):
        lines.append(Line(words=[Word(**w, line=idx, norm=R.normalise_token(w["text"])) for w in sorted(ws, key=lambda w: w["left"])]))
    return lines


def _token_matches(token: str, anchor_word: str, exact: bool = False, article: bool = False) -> bool:
    if not token:
        return False
    if article and anchor_word.startswith("ال") and not token.startswith("ال"):
        return False
    if exact or len(anchor_word) <= R.EXACT_MATCH_MAX_LEN or len(token) <= R.EXACT_MATCH_MAX_LEN:
        return token == anchor_word
    return fuzz.ratio(token, anchor_word) >= R.ANCHOR_WORD_SIMILARITY


def find_anchors(lines: list[Line]) -> list[Anchor]:
    """Every label on the sheet, longest match first at each position; blocked labels ("Doctor name") are dropped.

    Tesseract sometimes reads a short label as one word ("FileNo:"), so a multi-word anchor also matches its words
    written together.
    """
    candidates: list[tuple[int, int, Anchor]] = []
    for li, line in enumerate(lines):
        norms = [w.norm for w in line.words]
        for fname, anchors in R.ANCHORS.items():
            for anchor in anchors:
                parts = anchor.split()
                rtl = R.is_arabic(anchor)
                # Arabic labels read right to left, so their words are reversed on the page (left to right).
                variants = [list(reversed(parts)) if rtl else parts]
                if len(parts) > 1:
                    variants.append(["".join(parts)])
                exact = fname in R.EXACT_MATCH_FIELDS
                article = fname in R.ARTICLE_REQUIRED_FIELDS
                for seq in variants:
                    n = len(seq)
                    joined = n == 1 and len(parts) > 1
                    for start in range(len(norms) - n + 1):
                        if joined:
                            if fuzz.ratio(norms[start], seq[0]) < (100 if exact else R.JOINED_ANCHOR_SIMILARITY):
                                continue
                        elif not all(_token_matches(norms[start + k], seq[k], exact, article) for k in range(n)):
                            continue
                        end = start + n - 1
                        if _blocked(fname, norms, start, end, rtl):
                            continue
                        if anchor in R.AGE_NEEDS_LABEL_END and not _has_label_end(line.words, start, end, rtl):
                            continue
                        candidates.append((len(parts), n, Anchor(fname, li, start, end, rtl)))
    taken: set[tuple[int, int]] = set()
    result: list[Anchor] = []
    # Longest anchor first; for the same anchor, its words read separately before the joined-up form.
    for _, _, a in sorted(candidates, key=lambda c: (-c[0], -c[1])):
        span = {(a.line, i) for i in range(a.start, a.end + 1)}
        if span & taken:
            continue
        taken |= span
        result.append(a)
    return result


def _blocked(fname: str, norms: list[str], start: int, end: int, rtl: bool) -> bool:
    """The word read just before the label, or just after it, says the label is about someone else."""

    def at(i: int) -> str:
        return norms[i] if 0 <= i < len(norms) else ""

    # Left to right on the page: an Arabic label's preceding word is on its right, its following word on its left.
    before, after = (at(end + 1), at(start - 1)) if rtl else (at(start - 1), at(end + 1))
    return _is_blocker(before, R.BLOCKERS_BEFORE[fname]) or _is_blocker(after, R.BLOCKERS_AFTER[fname])


def _is_blocker(word: str, blockers: set[str]) -> bool:
    if not word:
        return False
    if word in blockers:
        return True
    return len(word) >= R.BLOCKER_FUZZY_MIN_LEN and any(
        len(b) >= R.BLOCKER_FUZZY_MIN_LEN and fuzz.ratio(word, b) >= R.BLOCKER_SIMILARITY for b in blockers
    )


def _has_label_end(words: list[Word], start: int, end: int, rtl: bool) -> bool:
    """The label is written as one: a colon on one of its words, or read as a word of its own on its value side."""
    colon = (":", "：")
    if any(c in w.text for w in words[start : end + 1] for c in colon):
        return True
    beside = start - 1 if rtl else end + 1
    return 0 <= beside < len(words) and bool(R.PUNCTUATION_ONLY.match(words[beside].text)) and any(c in words[beside].text for c in colon)


def _is_label_word(w: Word) -> bool:
    return len(w.text) > 1 and w.text.endswith(R.LABEL_END)


def _collect(words: list[Word], edge: float, rtl: bool, lh: float, first_gap: float, stops: set[int]) -> list[Word]:
    """Words from `edge` in reading direction, while the gaps stay small and no other label starts."""
    out: list[Word] = []
    order = sorted(range(len(words)), key=lambda i: -words[i].centre_x if rtl else words[i].centre_x)
    for i in order:
        w = words[i]
        if (w.centre_x >= edge) if rtl else (w.centre_x <= edge):
            continue  # behind the start (the label itself, or the other side of the line)
        gap = max(0.0, (edge - w.right) if rtl else (w.left - edge))
        if gap > (first_gap if not out else R.MAX_WORD_GAP) * lh:
            break
        if i in stops or _is_label_word(w) or w.conf < R.MIN_LOCATE_CONF:
            break
        if R.PUNCTUATION_ONLY.match(w.text):
            if out:
                break
        else:
            out.append(w)
        edge = min(edge, w.left) if rtl else max(edge, w.right)
    return out


def _value_words(anchor: Anchor, lines: list[Line], anchors: list[Anchor], max_tokens: int) -> tuple[list[Word], bool]:
    """The words of the value: beside the label in reading direction, else on the line below. → (words, same_line)."""
    line = lines[anchor.line]
    label = anchor.words(lines)
    lh = max(line.height, 1.0)
    label_left, label_right = min(w.left for w in label), max(w.right for w in label)
    stops = {i for a in anchors if a.line == anchor.line and a != anchor for i in range(a.start, a.end + 1)}
    keep = [i for i in range(len(line.words)) if not anchor.start <= i <= anchor.end]
    others = [line.words[i] for i in keep]
    other_stops = {j for j, i in enumerate(keep) if i in stops}
    found = _collect(others, label_left if anchor.rtl else label_right, anchor.rtl, lh, R.MAX_FIRST_GAP, other_stops)
    if found:
        return found[:max_tokens], True

    slack = R.BELOW_SLACK * lh
    for li in range(anchor.line + 1, len(lines)):
        below = lines[li]
        if below.centre_y - line.centre_y > R.MAX_LINE_BELOW * lh:
            break
        if R.BELOW_SKIPS_LABEL_LINES and any(_is_label_word(w) for w in below.words):
            continue  # the next row of labels ("Doctor name: …"), not this label's value
        below_stops = {i for a in anchors if a.line == li for i in range(a.start, a.end + 1)}
        if anchor.rtl:
            starts = [w for w in below.words if label_left - slack <= w.right <= label_right + slack]
            if not starts:
                continue
            edge = max(w.right for w in starts) + 1
        else:
            starts = [w for w in below.words if label_left - slack <= w.left <= label_right + slack]
            if not starts:
                continue
            edge = min(w.left for w in starts) - 1
        found = _collect(below.words, edge, anchor.rtl, max(below.height, 1.0), 1.0, below_stops)
        if found:
            return found[:max_tokens], False
    return [], False


def _ordered_text(words: list[Word]) -> str:
    joined = " ".join(w.text for w in words)
    ordered = sorted(words, key=lambda w: -w.centre_x if R.is_arabic(joined) else w.centre_x)
    return " ".join(w.text.strip(":：؛") for w in ordered).strip()


def _result(words: list[Word], value: str | int, uncertain: bool, prepared: Prepared, threshold: float) -> FieldResult:
    confidence = round(sum(w.conf for w in words) / len(words) / 100.0, 2)
    x, y, bw, bh = prepared.to_oriented_box(
        min(w.left for w in words), min(w.top for w in words), max(w.right for w in words), max(w.bottom for w in words)
    )
    return FieldResult(
        value=value,
        confidence=confidence,
        uncertain=uncertain or confidence < threshold or min(w.conf for w in words) < R.WEAKEST_WORD_CONF,
        box={"x": x, "y": y, "w": bw, "h": bh},
    )


def read_name(words: list[Word], prepared: Prepared, threshold: float) -> FieldResult:
    value = _ordered_text(words)
    if not value:
        return EMPTY
    return _result(words, value, not R.NAME_CHARS.match(value), prepared, threshold)


def read_national_id(words: list[Word], prepared: Prepared, threshold: float) -> FieldResult:
    taken: list[Word] = []
    for w in sorted(words, key=lambda w: w.left):  # digits read left to right in both languages
        if not any(c.isdigit() for c in w.text):
            break
        taken.append(w)
        if len(taken) >= R.ID_MAX_TOKENS:
            break
    if not taken:
        return EMPTY
    value = "".join(w.text.strip(":：؛") for w in taken).translate(R.ARABIC_INDIC)
    ok = bool(R.NATIONAL_ID.match(value)) and R.saudi_id_checksum_ok(value)
    return _result(taken, value, not ok, prepared, threshold)


def read_file_no(words: list[Word], prepared: Prepared, threshold: float) -> FieldResult:
    taken: list[Word] = []
    for w in sorted(words, key=lambda w: w.left):
        if not any(c.isalnum() for c in w.text):
            break
        taken.append(w)
        if len(taken) >= R.FILE_NO_MAX_TOKENS:
            break
    if not taken:
        return EMPTY
    parts = [w.text.strip(":：؛").translate(R.ARABIC_INDIC) for w in taken]
    value = "".join(parts) if all(p.isdigit() for p in parts) else " ".join(parts)
    return _result(taken, value, not R.FILE_NO.match(value), prepared, threshold)


def _digit_run(words: list[Word], allowed: Callable[[str], bool]) -> tuple[list[Word], bool]:
    """Words left to right with leading and trailing words that are not `allowed` dropped. → (words, clean): `clean` is
    False when such a word sits between two that are, so the value is not one run."""
    ordered = sorted(words, key=lambda w: w.left)
    keep = [i for i, w in enumerate(ordered) if allowed(w.text)]
    if not keep:
        return [], False
    run = ordered[keep[0] : keep[-1] + 1]
    return run, len(run) == len(keep)


def _plain(text: str) -> str:
    return text.strip(":：؛").translate(R.ARABIC_INDIC)


def read_mobile(words: list[Word], prepared: Prepared, threshold: float) -> FieldResult:
    """A Saudi mobile in any written form → `05XXXXXXXX`; anything else as read (Western digits), uncertain."""
    taken, clean = _digit_run(words, lambda t: any(c.isdigit() for c in t) or t.strip() in ("+", "-", "–"))
    taken = taken[: R.MOBILE_MAX_TOKENS]
    if not taken or not any(c.isdigit() for w in taken for c in w.text):
        return EMPTY
    # In an Arabic line Tesseract can put the plus after the country code («966+»): only its place is fixed.
    raw = " ".join(R.TRAILING_PLUS.sub(r"+\1", _plain(w.text)) for w in taken)
    match = R.SAUDI_MOBILE.match(R.MOBILE_SEPARATORS.sub("", raw))
    if match and clean:
        return _result(taken, "0" + match.group(1), False, prepared, threshold)
    return _result(taken, raw, True, prepared, threshold)


def read_age(words: list[Word], prepared: Prepared, threshold: float) -> FieldResult:
    """Whole years written beside an age label, with an optional unit («سنة», "years"). A date there is a birth date
    and is not read at all: the age stays empty and is never worked out from it."""
    raw = " ".join(_plain(w.text) for w in sorted(words, key=lambda w: w.left))
    if not raw:
        return EMPTY
    if R.DATE_LIKE.search(raw):
        return EMPTY
    tokens = [t for w in words for t in re.findall(r"\d+|[^\d\s]+", _plain(w.text))]
    numbers = [t for t in tokens if t.isdigit()]
    others = [R.normalise_token(t) for t in tokens if not t.isdigit()]
    if len(numbers) == 1 and R.AGE_NUMBER.match(numbers[0]) and all(o in R.AGE_UNITS for o in others if o):
        years = int(numbers[0])
        return _result(words, years, not R.AGE_MIN <= years <= R.AGE_MAX, prepared, threshold)
    return _result(words, raw, True, prepared, threshold)


Reader = Callable[[list[Word], Prepared, float], FieldResult]

READERS: dict[str, tuple[Reader, int]] = {
    "full_name": (read_name, R.NAME_MAX_TOKENS),
    "national_id": (read_national_id, R.ID_MAX_TOKENS),
    "mobile": (read_mobile, R.MOBILE_MAX_TOKENS),
    "age": (read_age, R.AGE_MAX_TOKENS),
    "medical_file_no": (read_file_no, R.FILE_NO_MAX_TOKENS),
}


Rereader = Callable[[list[Word], str], list[Word]]


def reread_languages(fname: str, words: list[Word]) -> tuple[str, ...]:
    """Languages for the second, single-line read of a value. A name is read in its own script; an ID or file number
    in both (Western digits and Latin letters read better with `eng`, Arabic-Indic digits with `ara`)."""
    if fname == "full_name":
        return ("ara",) if R.is_arabic("".join(w.text for w in words)) else ("eng",)
    return ("eng", "ara")


def make_rereader(binary: Image.Image, timeout: float) -> Rereader:
    """Reads the value's own area again as one line (`--psm 7`) in the value's language; boxes come back on `binary`."""
    import pytesseract

    def reread(words: list[Word], lang: str) -> list[Word]:
        lh = float(median(w.height for w in words))
        left = max(0, int(min(w.left for w in words) - R.REREAD_PAD_X * lh))
        top = max(0, int(min(w.top for w in words) - R.REREAD_PAD_Y * lh))
        right = min(binary.width, int(max(w.right for w in words) + R.REREAD_PAD_X * lh))
        bottom = min(binary.height, int(max(w.bottom for w in words) + R.REREAD_PAD_Y * lh))
        border = 12
        crop = ImageOps.expand(binary.crop((left, top, right, bottom)), border, fill=255)
        data = pytesseract.image_to_data(crop, lang=lang, config="--psm 7 --dpi 300", output_type=pytesseract.Output.DICT, timeout=timeout)
        shifted = []
        for line in lines_from_tsv(data):
            for w in line.words:
                if R.PUNCTUATION_ONLY.match(w.text) or _is_label_word(w):
                    continue
                shifted.append(replace(w, left=w.left + left - border, top=w.top + top - border, line=words[0].line))
        return shifted

    return reread


def _not_worse(reader: Reader, again: list[Word], words: list[Word], prepared: Prepared, threshold: float) -> bool:
    """A re-read replaces the first read only if it does not lose what the first read had: a value, or a value that
    passes its check (a Saudi mobile form, an ID checksum). A misread digit must not undo a good read."""
    first, second = reader(words, prepared, threshold), reader(again, prepared, threshold)
    if first.value is not None and second.value is None:
        return False
    return not (first.value is not None and not first.uncertain and second.uncertain)


def _mean_conf(words: list[Word]) -> float:
    return sum(w.conf for w in words) / len(words) if words else 0.0


def extract_fields(lines: list[Line], prepared: Prepared, threshold: float, reread: Rereader | None = None) -> dict[str, FieldResult]:
    anchors = find_anchors(lines)
    out: dict[str, FieldResult] = {}
    for fname in R.FIELDS:
        reader, max_tokens = READERS[fname]
        best: tuple[bool, float, FieldResult] | None = None
        for anchor in (a for a in anchors if a.field == fname):
            words, same_line = _value_words(anchor, lines, anchors, max_tokens)
            if not words:
                continue
            if reread is not None:
                for lang in reread_languages(fname, words):
                    again = reread(words, lang)[:max_tokens]
                    if again and _mean_conf(again) >= _mean_conf(words) and _not_worse(reader, again, words, prepared, threshold):
                        words = again
            if max(w.conf for w in words) < R.MIN_WORD_CONF:
                continue  # nothing on it Tesseract would stand behind: left empty rather than guessed
            result = reader(words, prepared, threshold)
            if result.value is None:
                continue
            key = (same_line and not result.uncertain, result.confidence, result)
            if best is None or key[:2] > best[:2]:
                best = key
        out[fname] = best[2] if best else EMPTY
    return out


def read_sheet(
    data: bytes, *, languages: str = "ara+eng", threshold: float = 0.80, timeout: float = 30.0, max_pixels: int = 40_000_000
) -> dict[str, Any]:
    """Image bytes → the docgen `/ocr/fields` response body. Raises ImageRejected for a bad image.

    With `ara+eng`, Tesseract sometimes reads a short English label in an Arabic line as Arabic ("ID No:" → «وول»).
    When a field is still empty after that read, the page is read once more with `eng` alone and only the empty
    fields are taken from it.
    """
    oriented = decode(data, max_pixels)
    prepared = prepare(oriented)
    reread = make_rereader(prepared.binary, timeout)
    fields = extract_fields(run_tesseract(prepared.binary, languages, timeout), prepared, threshold, reread)
    if R.ENGLISH_PASS and languages != "eng" and any(f.value is None for f in fields.values()):
        again = extract_fields(run_tesseract(prepared.binary, "eng", timeout), prepared, threshold, reread)
        fields = {k: (again[k] if v.value is None else v) for k, v in fields.items()}
    width, height = prepared.oriented_size
    return {"width": width, "height": height, "fields": {k: v.as_dict() for k, v in fields.items()}}
