"""Consultant query rewriting (app/llm/rewrite.py): the question's rewordings are searched together with it."""

from collections.abc import Iterator
from types import SimpleNamespace
from typing import Any

import pytest
from fastapi.testclient import TestClient

from app.core.config import Settings
from app.llm.client import Budget, ClaudeClient
from app.llm.rewrite import QueryRewriter, _clean
from app.main import create_app
from tests.conftest import FakeAnthropic, grounded_answer, message

AUTH = {"X-Service-Token": "test-token"}
OFF_WORDING = "ما هو سعر الذهب اليوم في الأسواق؟"  # retrieval alone refuses this (see test_api)
ON_TOPIC = "هل يجب الحصول على موافقة المريض المكتوبة قبل الإجراء؟"


def is_rewrite(kwargs: dict[str, Any]) -> bool:
    return "queries" in kwargs["output_config"]["format"]["schema"]["properties"]


def rewriting(queries: list[str] | None) -> Any:
    """Answers the rewrite call with `queries` (None: a refusal), then behaves like grounded_answer."""

    def respond(kwargs: dict[str, Any], n: int) -> SimpleNamespace:
        if is_rewrite(kwargs):
            if queries is None:
                return message(None, stop_reason="refusal", category="cyber")
            return message({"queries": queries}, model="claude-haiku-5-5")
        return grounded_answer(kwargs, n)

    return respond


@pytest.fixture
def make_client(settings: Settings) -> Iterator[Any]:
    clients: list[TestClient] = []

    def make(responder: Any, variants: int = 4) -> tuple[TestClient, FakeAnthropic]:
        fake = FakeAnthropic(responder)
        tc = TestClient(create_app(settings.model_copy(update={"consult_query_variants": variants}), anthropic_client=fake))
        tc.__enter__()
        clients.append(tc)
        return tc, fake

    yield make
    for tc in clients:
        tc.__exit__(None, None, None)


def test_a_reworded_question_finds_the_sources_its_own_wording_misses(make_client: Any) -> None:
    tc, fake = make_client(rewriting([ON_TOPIC, "موافقة المريض قبل الإجراء"]))
    body = tc.post("/v1/consult", headers=AUTH, json={"question": OFF_WORDING}).json()
    assert body["status"] == "answered"
    assert len(fake.calls) == 2 and is_rewrite(fake.calls[0])
    assert fake.calls[0]["model"] == "claude-haiku-5-5"
    assert f"<question>{OFF_WORDING}</question>" in fake.calls[0]["messages"][0]["content"]
    run = body["run"]
    assert run["retrieval"]["query_variants"] == 2 and run["rewrite_prompt_version"] == "consult-rewrite-v1"
    assert [c["model_served"] for c in run["llm"]] == ["claude-haiku-5-5", "claude-opus-5-5"]
    assert run["cost_usd"] == pytest.approx(sum(c["cost_usd"] for c in run["llm"]), abs=1e-6)


def test_the_rewrite_sees_the_earlier_turns(make_client: Any) -> None:
    tc, fake = make_client(rewriting([ON_TOPIC]))
    history = [{"question": "ما عقوبة عدم أخذ الموافقة؟", "answer": "غرامة مالية."}]
    tc.post("/v1/consult", headers=AUTH, json={"question": "وماذا عن الإنذار؟", "history": history})
    prompt = fake.calls[0]["messages"][0]["content"]
    assert "<history>" in prompt and "ما عقوبة عدم أخذ الموافقة؟" in prompt


def test_a_failed_rewrite_falls_back_to_the_question_alone(make_client: Any) -> None:
    tc, _ = make_client(rewriting(None))
    body = tc.post("/v1/consult", headers=AUTH, json={"question": ON_TOPIC}).json()
    assert body["status"] == "answered" and body["run"]["retrieval"]["query_variants"] == 0
    assert len(body["run"]["llm"]) == 2  # the refused rewrite is still recorded (and costed)


def test_a_refused_question_still_records_the_rewrite_call(make_client: Any) -> None:
    tc, fake = make_client(rewriting(["سعر الذهب"]))
    body = tc.post("/v1/consult", headers=AUTH, json={"question": OFF_WORDING}).json()
    assert body["status"] == "refused_retrieval"
    assert len(fake.calls) == 1 and len(body["run"]["llm"]) == 1


def test_no_rewrite_when_it_is_off(make_client: Any) -> None:
    tc, fake = make_client(rewriting([ON_TOPIC]), variants=0)
    tc.post("/v1/consult", headers=AUTH, json={"question": ON_TOPIC})
    assert not any(is_rewrite(c) for c in fake.calls)


def test_no_rewrite_call_when_the_budget_cannot_cover_it(settings: Settings) -> None:
    fake = FakeAnthropic(rewriting([ON_TOPIC]))
    rewriter = QueryRewriter(
        ClaudeClient(fake, "claude-opus-5-5", "global", False), settings.model_copy(update={"consult_query_variants": 4})
    )
    assert rewriter.rewrite(ON_TOPIC, [], Budget(0.000001)).queries == [] and fake.calls == []
    # Enough for the rewrite alone, but not with the answer's reserve on top: the answer comes first.
    assert rewriter.rewrite(ON_TOPIC, [], Budget(0.01), reserve_usd=0.5).queries == [] and fake.calls == []
    assert rewriter.rewrite("سؤال آخر", [], Budget(1.0), reserve_usd=0.5).queries == [ON_TOPIC] and len(fake.calls) == 1


def test_clean_drops_the_question_duplicates_and_extras() -> None:
    raw = ["  سؤال  أول ", "سؤال أول", "السؤال", "", 7, "ثالث", "رابع", "خامس"]
    assert _clean(raw, "السؤال", 3) == ["سؤال أول", "ثالث", "رابع"]
    assert _clean("not a list", "السؤال", 3) == []
