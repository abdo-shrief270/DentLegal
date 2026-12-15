"""Knowledge-cards files (dentlegal-cards/1): parsing, chunks, ingestion, labels and card-gold evals. Synthetic text only."""

import json
import uuid
from collections.abc import Iterator
from pathlib import Path
from typing import Any

import psycopg
import pytest
import yaml
from fastapi.testclient import TestClient
from psycopg_pool import ConnectionPool

from app.core.config import Settings
from app.eval.datasets import Gold, load
from app.ingest import cards
from app.ingest.progress import VersionProgress
from app.ingest.service import SourceMeta, ingest_cards
from app.main import create_app
from app.retrieval.models import HashingEmbedder
from app.retrieval.repository import ChunkRow
from tests.conftest import FakeAnthropic

ROOT = Path(__file__).parents[2]
TEMPLATE = ROOT / "docs/ingestion/knowledge-cards-template.md"
AUTH = {"X-Service-Token": "test-token"}

FRONT = "---\nformat: dentlegal-cards/1\nsource_title: مصدر تجريبي\n---\n\n"


def card(cid: str = "TST-0001", *, page: str = "12", extra: str = "", original: str = "> نص تجريبي أول.\n> نص تجريبي ثان.") -> str:
    return (
        f"## {cid} — عنوان تجريبي\n\n```yaml\nid: {cid}\nchapter: فصل تجريبي\npage: {page}\ndefense_type: formal\n"
        f'defense_role: defense\nkeywords: [قرنفلزم]\narticles: ["المادة (5) — نظام تجريبي"]\n```\n\n'
        f"### النص الأصلي\n\n{original}\n\n### القاعدة المستخلصة\n\nقاعدة تجريبية.\n\n"
        f"### أسئلة الاختبار\n\n- سؤال تجريبي عن الحالة؟\n- استعلام قصير\n{extra}\n"
    )


def test_the_template_is_a_valid_file() -> None:
    parsed = cards.parse(TEMPLATE.read_text(encoding="utf-8"))
    assert [c.id for c in parsed.cards] == ["XXX-0001", "XXX-0002"]
    assert (parsed.cards[1].page_from, parsed.cards[1].page_to) == (23, 24)
    assert cards.looks_like_cards(TEMPLATE.read_bytes())


def test_display_text_marks_derived_sections_and_hides_keywords_and_questions() -> None:
    parsed = cards.parse(FRONT + card())
    c = parsed.cards[0]
    text = c.display_text()
    assert "نص تجريبي أول." in text and ">" not in text
    assert "القاعدة المستخلصة" in text and cards.DERIVED_NOTE in text
    assert "المادة (5) — نظام تجريبي" in text
    assert "قرنفلزم" not in text and "سؤال تجريبي" not in text
    assert c.questions == ["سؤال تجريبي عن الحالة؟", "استعلام قصير"]

    [chunk] = cards.to_chunks(parsed, "SRC-ABC", "v1")
    assert chunk.chunk_key == "SRC-ABC:v1:TST-0001" and chunk.chunk_type == "card"
    assert chunk.heading_path == ["فصل تجريبي", "عنوان تجريبي"] and (chunk.page_from, chunk.page_to) == (12, 12)
    assert "قرنفلزم" in chunk.search_text and "قرنفلزم" not in chunk.display_text


def test_long_cards_are_split_into_keyed_pieces() -> None:
    original = "\n".join(f"> جملة تجريبية طويلة رقم {i} تتكرر لاختبار تقسيم البطاقة إلى أجزاء متعددة." for i in range(80))
    chunks = cards.to_chunks(cards.parse(FRONT + card(original=original)), "S", "v1")
    assert len(chunks) > 1
    assert [c.chunk_key for c in chunks][:2] == ["S:v1:TST-0001-p1", "S:v1:TST-0001-p2"]
    assert {cards.card_id_of(c.chunk_key) for c in chunks} == {"TST-0001"}


def test_errors_are_collected_and_warnings_reported() -> None:
    no_text = card("TST-0002").replace("> نص تجريبي أول.\n> نص تجريبي ثان.", "")
    bad = "---\nformat: other\n---\n" + card(page="x") + no_text + card("TST-0003") + card("TST-0003")
    with pytest.raises(cards.CardsError) as exc:
        cards.parse(bad)
    msg = str(exc.value)
    assert "format" in msg and "source_title" in msg
    assert "TST-0001: page" in msg and "TST-0002: قسم «### النص الأصلي»" in msg and "TST-0003: المعرف مكرر" in msg

    parsed = cards.parse(FRONT + card(original="> نص فيه 〔؟〕 موضع.", extra="\n### قسم غير معروف\n\nنص.\n"))
    joined = "\n".join(parsed.warnings)
    assert "〔؟〕" in joined and "قسم غير معروف" in joined


def test_pdfs_are_not_mistaken_for_cards() -> None:
    assert not cards.looks_like_cards(b"%PDF-1.7\n")
    assert not cards.looks_like_cards(b"---\ntitle: x\n---\n")


def test_card_labels_and_gold() -> None:
    row = ChunkRow(1, "SRC-ABC", "مصدر", None, "SRC-ABC:v1:TST-0001-p2", "card", None, None, ["فصل", "عنوان"], "", "")
    assert row.label == "عنوان · TST-0001"
    gold = Gold("", None, None, "TST-0001")
    assert gold.matches("SRC-ANY", None, None, row.chunk_key)
    assert not gold.matches("SRC-ANY", None, None, "SRC-ANY:v1:TST-0002")
    assert gold.hit_by_label([row.label]) and not gold.hit_by_label(["المادة 1"])
    assert Gold("HPPL", 21, None).hit_by_label(["المادة 21"])


def test_cli_writes_an_eval_set(tmp_path: Path) -> None:
    src = tmp_path / "c.md"
    src.write_text(FRONT + card() + card("TST-0002"), encoding="utf-8")
    out = tmp_path / "set.yaml"
    assert cards.main([str(src), "--eval-set", str(out)]) == 0
    data = yaml.safe_load(out.read_text(encoding="utf-8"))
    assert data["kind"] == "consult" and len(data["items"]) == 4
    assert data["items"][0]["gold"] == [{"card": "TST-0001"}]
    ds = load("set", root=tmp_path)
    assert ds.items[2].gold[0].card == "TST-0002"


def test_the_committed_judicial_set_loads() -> None:
    ds = load("judicial_v1")
    assert ds.kind == "consult" and len(ds.items) > 40
    assert all(g.card and not g.source for i in ds.items for g in i.gold)


# --- /v1/kb/ingest ------------------------------------------------------------------------------------------------------


@pytest.fixture
def client(settings: Settings) -> Iterator[TestClient]:
    with TestClient(create_app(settings, anthropic_client=FakeAnthropic(lambda kw, n: None))) as tc:
        yield tc


@pytest.fixture
def version(db_url: str) -> dict[str, str]:
    source_id, version_id = str(uuid.uuid4()), str(uuid.uuid4())
    code = f"T{uuid.uuid4().hex[:8].upper()}"
    with psycopg.connect(db_url, autocommit=True) as conn:
        conn.execute(
            "INSERT INTO knowledge_sources (id, code, title_ar, type) VALUES (%s, %s, %s, 'guideline')", [source_id, code, "مصدر تجريبي"]
        )
        conn.execute(
            "INSERT INTO knowledge_source_versions (id, source_id, version_label, status) VALUES (%s, %s, 'v1', 'processing')",
            [version_id, source_id],
        )
    return {"version_id": version_id, "source_code": code, "source_title": "مصدر تجريبي", "version_label": "v1"}


def post(tc: TestClient, opts: dict[str, str], data: bytes, name: str = "s.md") -> Any:
    return tc.post(
        "/v1/kb/ingest",
        headers=AUTH,
        files={"file": (name, data, "text/markdown")},
        data={"options": json.dumps({**opts, "mode": "auto"})},
    )


def test_ingesting_a_cards_file_writes_card_chunks_for_review(client: TestClient, version: dict[str, str], db_url: str) -> None:
    r = post(client, version, (FRONT + card() + card("TST-0002")).encode())
    assert r.status_code == 200, r.text
    report = r.json()
    assert report["status"] == "ingested" and report["extraction_method"] == "cards"
    assert report["chunks_by_type"] == {"card": 2} and report["cards"] == 2 and report["test_questions"] == 4
    with psycopg.connect(db_url, autocommit=True) as conn:
        rows = conn.execute(
            "SELECT chunk_key, status, embedding IS NOT NULL, page_from FROM knowledge_chunks WHERE version_id = %s ORDER BY ordinal",
            [version["version_id"]],
        ).fetchall()
    code = version["source_code"]
    assert rows == [(f"{code}:v1:TST-0001", "review", True, 12), (f"{code}:v1:TST-0002", "review", True, 12)]


def test_invalid_cards_and_other_files_are_rejected(client: TestClient, version: dict[str, str]) -> None:
    r = post(client, version, b"---\nformat: dentlegal-cards/1\n---\nno cards\n")
    assert r.status_code == 422 and r.json()["error"]["code"] == "invalid_cards"
    r = post(client, version, b"# just markdown\n")
    assert r.status_code == 415


def test_ingestion_records_its_progress_on_the_version(client: TestClient, version: dict[str, str], db_url: str) -> None:
    seen: list[tuple[str, int, int]] = []
    with psycopg.connect(db_url, autocommit=True) as conn:
        parsed = cards.parse(FRONT + card() + card("TST-0002"))

        with ConnectionPool(db_url, min_size=1, max_size=2, kwargs={"autocommit": True}) as pool:
            recorder = VersionProgress(pool, version["version_id"], min_interval=0)

            def progress(stage: str, done: int, total: int) -> None:
                seen.append((stage, done, total))
                recorder(stage, done, total)

            meta = SourceMeta(version["version_id"], version["source_code"], version["source_title"], "v1")
            ingest_cards(conn, meta, (FRONT + card() + card("TST-0002")).encode(), HashingEmbedder(), progress)
        stored = conn.execute("SELECT progress FROM knowledge_source_versions WHERE id = %s", [version["version_id"]]).fetchone()
    assert len(parsed.cards) == 2
    assert seen == [("embedding", 0, 2), ("saving", 0, 2)]
    assert stored is not None and stored[0] == {"stage": "saving", "done": 0, "total": 2}
