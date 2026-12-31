"""Knowledge cards (format `dentlegal-cards/1`, docs/knowledge-cards.md): a Markdown file of pre-structured units → chunks.

For sources that are not laws with articles, e.g. model judicial reasonings: someone (a person, or a prompt) has already
cut the source into cards, so no layout guessing is needed. One card is one retrieval unit (split only if it is long),
keyed by its id, with the book's printed page. Only the sections in INDEXED reach the model; drafting wording, test
questions and anything else in the file are left out, so the model can only cite the source text and the card's notes.

    ---
    format: dentlegal-cards/1
    source_title: …
    ---
    ## JUD-0001 — title
    ```yaml
    id: JUD-0001
    page: 22
    …
    ```
    ### النص الأصلي
    > …
    ### أسئلة الاختبار
    - …
"""

from __future__ import annotations

import argparse
import re
import sys
from dataclasses import dataclass, field
from pathlib import Path

import yaml

from app.ingest.chunker import TOKENS_PER_WORD, Chunk, split_lines
from app.text.normalize import search_text

FORMAT = "dentlegal-cards/1"
CARD_ID = re.compile(r"^[A-Z][A-Z0-9]{1,9}-\d{1,6}$")
CARD_HEADING = re.compile(r"^## ([A-Z][A-Z0-9]{1,9}-\d{1,6})\s*[—–-]\s*(.+?)\s*$", re.M)
YAML_BLOCK = re.compile(r"```ya?ml\s*\n(.*?)\n```", re.S)
SECTION = re.compile(r"^### (.+?)\s*\n(.*?)(?=^### |\Z)", re.S | re.M)
ORIGINAL = "النص الأصلي"
QUESTIONS = "أسئلة الاختبار"
# Section → (shown as, written by the card's author rather than quoted from the source).
INDEXED: dict[str, tuple[str, bool]] = {
    ORIGINAL: ("النص الأصلي", False),
    "القاعدة المستخلصة": ("القاعدة المستخلصة", True),
    "شروط التطبيق": ("شروط التطبيق", True),
    "الاستثناءات والقيود": ("الاستثناءات والقيود", True),
    "ما قد يستعمل ضد المدعى عليه": ("ما قد يُستعمل ضد المدعى عليه", True),
    "ملاحظة التكييف": ("ملاحظة التكييف", True),
}
KNOWN = {*INDEXED, QUESTIONS}
DEFENSE_TYPES = {"formal": "دفع شكلي", "procedural": "دفع إجرائي", "substantive": "دفع موضوعي", "evidence": "دفع إثبات"}
ROLES = {"defense": "لمصلحة المدعى عليه", "counter": "قد يُستعمل ضد المدعى عليه", "both": "ذو حدين"}
CONVERSIONS = {"direct", "conditional", "inferential", "not_convertible"}
DERIVED_NOTE = "(صياغة مُعدّ البطاقة، ليست نصاً من المصدر)"


class CardsError(ValueError):
    """The file is not a valid cards file; the message lists every problem found."""


@dataclass
class Card:
    id: str
    title: str
    chapter: str
    page_from: int
    page_to: int
    defense_type: str | None
    defense_role: str | None
    conversion: str | None
    articles: list[str]
    keywords: list[str]
    related: list[str]
    sections: dict[str, str]
    questions: list[str]

    def display_text(self) -> str:
        """What the model reads and may quote: the source text verbatim, the card's notes marked as such."""
        pages = f"ص {self.page_from}" if self.page_from == self.page_to else f"ص {self.page_from}–{self.page_to}"
        lines = [self.title, f"{self.chapter} — {pages}" if self.chapter else pages]
        tags = [t for t in (DEFENSE_TYPES.get(self.defense_type or ""), ROLES.get(self.defense_role or "")) if t]
        if tags:
            lines.append("التصنيف: " + " · ".join(tags))
        if self.articles:
            lines.append("المواد المذكورة في الأصل: " + "؛ ".join(self.articles))
        for name, (shown, derived) in INDEXED.items():
            body = self.sections.get(name, "").strip()
            if not body:
                continue
            lines.append(f"{shown} {DERIVED_NOTE}:" if derived else f"{shown}:")
            lines += [re.sub(r"^>\s?", "", line).strip() for line in body.splitlines() if line.strip()]
        return "\n".join(lines)


@dataclass
class CardsFile:
    meta: dict[str, object]
    cards: list[Card]
    warnings: list[str] = field(default_factory=list)

    @property
    def source_title(self) -> str:
        return str(self.meta.get("source_title") or "")


def looks_like_cards(data: bytes) -> bool:
    head = data[:4000].lstrip(b"\xef\xbb\xbf").lstrip()
    return head.startswith(b"---") and FORMAT.encode() in head


def parse(text: str) -> CardsFile:
    """Raises CardsError with every problem when the file can't be ingested; smaller issues come back as warnings."""
    errors: list[str] = []
    warnings: list[str] = []
    text = text.lstrip("﻿").replace("\r\n", "\n")
    front = re.match(r"^---\n(.*?)\n---\n", text, re.S)
    meta: dict[str, object] = {}
    if not front:
        errors.append("الملف لا يبدأ بكتلة بيانات المصدر بين سطرين «---».")
    else:
        try:
            meta = yaml.safe_load(front.group(1)) or {}
        except yaml.YAMLError as exc:
            errors.append(f"بيانات المصدر ليست YAML صحيحة: {exc}")
        if meta.get("format") != FORMAT:
            errors.append(f"قيمة format يجب أن تكون «{FORMAT}».")
        if not str(meta.get("source_title") or "").strip():
            errors.append("source_title مطلوب في بيانات المصدر.")

    headings = list(CARD_HEADING.finditer(text))
    if not headings:
        errors.append("لا توجد بطاقات: كل بطاقة تبدأ بسطر «## المعرف — العنوان»، مثل «## JUD-0001 — عنوان الوحدة».")
    cards: list[Card] = []
    seen: set[str] = set()
    for i, h in enumerate(headings):
        body = text[h.end() : headings[i + 1].start() if i + 1 < len(headings) else len(text)]
        card, problems = _card(h.group(1), h.group(2), body)
        where = h.group(1)
        errors += [f"{where}: {p}" for p in problems if not p.startswith("~")]
        warnings += [f"{where}: {p[1:]}" for p in problems if p.startswith("~")]
        if card is None:
            continue
        if card.id in seen:
            errors.append(f"{where}: المعرف مكرر.")
        seen.add(card.id)
        cards.append(card)
    for card in cards:
        missing = [r for r in card.related if r not in seen]
        if missing:
            warnings.append(f"{card.id}: يشير إلى بطاقات غير موجودة في الملف: {', '.join(missing)}")
    if errors:
        raise CardsError("\n".join(errors))
    return CardsFile(meta, cards, warnings)


def _card(card_id: str, title: str, body: str) -> tuple[Card | None, list[str]]:
    problems: list[str] = []
    block = YAML_BLOCK.search(body)
    if not block:
        return None, ["لا توجد كتلة ```yaml``` لبيانات البطاقة."]
    try:
        m = yaml.safe_load(block.group(1)) or {}
    except yaml.YAMLError as exc:
        return None, [f"بيانات البطاقة ليست YAML صحيحة: {exc}"]
    if str(m.get("id")) != card_id:
        problems.append(f"id في بيانات البطاقة ({m.get('id')}) لا يطابق العنوان ({card_id}).")
    if not CARD_ID.match(card_id):
        problems.append("المعرف يجب أن يكون حروفاً لاتينية كبيرة ثم شرطة ثم رقماً، مثل JUD-0001.")
    pages = _pages(m.get("page"))
    if pages is None:
        problems.append("page مطلوب: رقم الصفحة المطبوعة في المصدر (مثل 22) أو مدى (مثل 22-23).")
    sections = {s.group(1).strip(): s.group(2).strip() for s in SECTION.finditer(body[block.end() :])}
    if not sections.get(ORIGINAL):
        problems.append("قسم «### النص الأصلي» مطلوب وغير فارغ.")
    for name in sections:
        if name not in KNOWN:
            problems.append(f"~قسم غير معروف «{name}» لن يُفهرس.")
    for key, allowed in (("defense_type", DEFENSE_TYPES), ("defense_role", ROLES), ("conversion", CONVERSIONS)):
        if m.get(key) is not None and m[key] not in allowed:
            problems.append(f"~{key}={m[key]} غير معروف (المسموح: {', '.join(allowed)}).")
    questions = [re.sub(r"^[-*]\s*", "", q).strip() for q in sections.get(QUESTIONS, "").splitlines() if q.strip()]
    if not questions:
        problems.append("~لا توجد «أسئلة الاختبار»؛ لن تدخل هذه البطاقة في اختبار الاسترجاع.")
    if "〔؟〕" in sections.get(ORIGINAL, ""):
        problems.append(f"~في النص الأصلي {sections[ORIGINAL].count('〔؟〕')} موضع غير مقروء 〔؟〕.")
    if any(p for p in problems if not p.startswith("~")) or pages is None:
        return None, problems
    return (
        Card(
            id=card_id,
            title=title.strip(),
            chapter=str(m.get("chapter") or "").strip(),
            page_from=pages[0],
            page_to=pages[1],
            defense_type=m.get("defense_type"),
            defense_role=m.get("defense_role"),
            conversion=m.get("conversion"),
            articles=[str(a).strip() for a in m.get("articles") or []],
            keywords=[str(k).strip() for k in m.get("keywords") or []],
            related=[str(r).strip() for r in m.get("related") or []],
            sections=sections,
            questions=questions,
        ),
        problems,
    )


def _pages(value: object) -> tuple[int, int] | None:
    if isinstance(value, int) and value > 0:
        return value, value
    m = re.match(r"^\s*(\d+)\s*(?:[-–]\s*(\d+))?\s*$", str(value or ""))
    if not m:
        return None
    a = int(m.group(1))
    b = int(m.group(2) or a)
    return (a, b) if b >= a else None


def to_chunks(cards: CardsFile, source_code: str, version_label: str) -> list[Chunk]:
    chunks: list[Chunk] = []
    for card in cards.cards:
        text = card.display_text()
        pieces = split_lines(text.split("\n"))
        # Keywords and article names help the keyword search find the card; the model never sees them as quotable text.
        extra = " ".join([*card.keywords, *card.articles])
        for i, piece in enumerate(pieces, start=1):
            chunks.append(
                Chunk(
                    chunk_key=f"{source_code}:{version_label}:{card.id}" + (f"-p{i}" if len(pieces) > 1 else ""),
                    ordinal=len(chunks) + 1,
                    chunk_type="card",
                    article_no=None,
                    paragraph_ref=None,
                    heading_path=[p for p in (card.chapter, card.title) if p],
                    page_from=card.page_from,
                    page_to=card.page_to,
                    display_text=piece,
                    search_text=search_text(piece + "\n" + extra),
                    token_count=min(32000, int(len(piece.split()) * TOKENS_PER_WORD)),
                )
            )
    return chunks


def card_id_of(chunk_key: str) -> str:
    """`CODE:edition:JUD-0001-p2` → `JUD-0001`."""
    return re.sub(r"(-p\d+)?\+*$", "", chunk_key.rsplit(":", 1)[-1])


def main(argv: list[str] | None = None) -> int:
    """`python -m app.ingest.cards FILE…`: check a cards file before uploading it."""
    ap = argparse.ArgumentParser(description="Check a knowledge-cards file (dentlegal-cards/1) before uploading it.")
    ap.add_argument("files", nargs="+", type=Path)
    ap.add_argument(
        "--eval-set",
        type=Path,
        help="also write a consult eval set (YAML) from the files' test questions; gold = each question's card",
    )
    args = ap.parse_args(argv)
    eval_items: list[dict[str, object]] = []
    status = 0
    for path in args.files:
        print(f"== {path}")
        try:
            parsed = parse(path.read_text(encoding="utf-8"))
        except CardsError as exc:
            print("لا يمكن رفعه:\n" + str(exc))
            status = 1
            continue
        chunks = to_chunks(parsed, "SRC", "check")
        questions = sum(len(c.questions) for c in parsed.cards)
        longest = max(chunks, key=lambda c: c.token_count)
        print(f"صالح: {len(parsed.cards)} بطاقة → {len(chunks)} مقطع · {questions} سؤال اختبار · أطول مقطع ≈ {longest.token_count} token")
        for w in parsed.warnings:
            print("تنبيه: " + w)
        for card in parsed.cards:
            for n, q in enumerate(card.questions, 1):
                eval_items.append({"id": f"{card.id}-q{n}", "question": q, "answerable": True, "gold": [{"card": card.id}]})
    if args.eval_set and status == 0:
        names = ", ".join(p.name for p in args.files)
        header = (
            f"# Generated by `python -m app.ingest.cards --eval-set` from: {names}\n"
            "# Questions only (no source text). gold = the card that answers it; any source code matches.\n"
        )
        body = yaml.safe_dump(
            {"kind": "consult", "verified": False, "items": eval_items},
            allow_unicode=True,
            sort_keys=False,
            width=1000,
        )
        args.eval_set.write_text(header + body, encoding="utf-8")
        print(f"اختبار: {len(eval_items)} سؤال → {args.eval_set}")
    return status


if __name__ == "__main__":
    sys.exit(main())
