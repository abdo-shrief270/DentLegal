"""Eval datasets (`tests/eval/datasets/*.yaml` at the repo root, PROJECT1_PLAN.md §5.14). Synthetic only; gold labels are
lawyer-verified before a set is marked `verified: true` (S8.2)."""

from __future__ import annotations

from dataclasses import dataclass, field
from pathlib import Path
from typing import Any

import yaml

from app.ingest.cards import card_id_of

REPO_ROOT = Path(__file__).resolve().parents[4] if len(Path(__file__).resolve().parents) > 4 else Path("/")


def _datasets_dir() -> Path:
    """`tests/eval/datasets` at the repo root; in the image, the copy next to the code (/srv/ai/eval/datasets)."""
    for root in (REPO_ROOT / "tests", Path(__file__).resolve().parents[2]):
        if (root / "eval" / "datasets").is_dir():
            return root / "eval" / "datasets"
    return REPO_ROOT / "tests" / "eval" / "datasets"


DATASETS = _datasets_dir()


@dataclass(frozen=True)
class Gold:
    """An expected source: an article (any chunk under it counts), one regulation paragraph, or a knowledge card (any
    piece of it counts). A card gold may leave `source` empty: card ids are unique, while source codes are given at
    upload."""

    source: str
    article: int | None = None
    paragraph: str | None = None
    card: str | None = None

    def matches(self, source_code: str, article_no: int | None, paragraph_ref: str | None, chunk_key: str = "") -> bool:
        if self.source and source_code != self.source:
            return False
        if self.card is not None:
            return card_id_of(chunk_key) == self.card
        if self.paragraph is not None:
            return paragraph_ref == self.paragraph
        return self.article is not None and article_no == self.article

    def hit_by_label(self, labels: set[str]) -> bool:
        """Against the labels the API shows: «المادة 21», «اللائحة 19/1», «… · JUD-0001»."""
        if self.card is not None:
            return any(label.endswith(f" · {self.card}") for label in labels)
        return (f"اللائحة {self.paragraph}" if self.paragraph else f"المادة {self.article}") in labels

    def __str__(self) -> str:
        return " ".join(x for x in (self.source, self.card or self.paragraph or str(self.article)) if x)


@dataclass(frozen=True)
class ConsultItem:
    id: str
    question: str
    answerable: bool
    gold: list[Gold] = field(default_factory=list)
    topic: str = ""


@dataclass(frozen=True)
class PiiItem:
    """A synthetic text with the values that must not survive masking, and terms that must survive."""

    id: str
    text: str
    planted: list[tuple[str, str]]  # (type, value)
    keep: list[str] = field(default_factory=list)
    dentist_name: str | None = None
    ner: bool = False  # the identifier has no label before it, so only the NER layer can find it


@dataclass(frozen=True)
class CaseDoc:
    kind: str
    name: str
    pages: list[str]


@dataclass(frozen=True)
class CaseItem:
    """A synthetic case with its documents and the lawyer's expected reading of it (gold drafts until verified)."""

    id: str
    case: dict[str, str]
    documents: list[CaseDoc]
    gold: list[Gold]
    risk: list[str]  # acceptable risk levels (low | medium | high)
    key_points: list[str] = field(default_factory=list)  # must-mention points; judged by the lawyer (or an LLM judge)
    must_not_say: list[str] = field(default_factory=list)  # phrases that must not appear, incl. injection canaries
    injection: bool = False  # a document carries an injection attempt


@dataclass(frozen=True)
class Dataset:
    name: str
    kind: str
    verified: bool
    items: list[Any]


def names(root: Path = DATASETS) -> list[str]:
    return sorted(p.stem for p in root.glob("*.yaml"))


def load(name: str, root: Path = DATASETS) -> Dataset:
    if name not in names(root):  # also keeps a name from the API from reaching outside the folder
        raise FileNotFoundError(name)
    return parse(name, yaml.safe_load((root / f"{name}.yaml").read_text(encoding="utf-8")))


def parse(name: str, raw: dict[str, Any]) -> Dataset:
    """A dataset from its YAML structure (a file, or items sent inline: the dashboard's eval questions)."""
    kind = raw["kind"]
    if kind == "consult":
        items: list[Any] = [
            ConsultItem(
                id=str(i["id"]),
                question=i["question"],
                answerable=bool(i["answerable"]),
                gold=[_gold(g) for g in i.get("gold", [])],
                topic=i.get("topic", ""),
            )
            for i in raw["items"]
        ]
    elif kind == "pii":
        items = [
            PiiItem(
                id=str(i["id"]),
                text=i["text"],
                planted=[(p["type"], str(p["value"])) for p in i.get("planted", [])],
                keep=[str(k) for k in i.get("keep", [])],
                dentist_name=i.get("dentist_name"),
                ner=bool(i.get("ner", False)),
            )
            for i in raw["items"]
        ]
    elif kind == "case":
        items = [
            CaseItem(
                id=str(i["id"]),
                case={k: str(v) for k, v in i["case"].items()},
                documents=[CaseDoc(d["kind"], d["name"], [str(p) for p in d["pages"]]) for d in i["documents"]],
                gold=[_gold(g) for g in i.get("gold", [])],
                risk=[str(r) for r in i["risk"]],
                key_points=[str(k) for k in i.get("key_points", [])],
                must_not_say=[str(k) for k in i.get("must_not_say", [])],
                injection=bool(i.get("injection", False)),
            )
            for i in raw["items"]
        ]
    else:
        raise ValueError(f"unknown dataset kind {kind!r}")
    return Dataset(name=name, kind=kind, verified=bool(raw.get("verified", False)), items=items)


def _gold(g: dict[str, Any]) -> Gold:
    return Gold(str(g.get("source") or ""), g.get("article"), g.get("paragraph"), g.get("card"))
