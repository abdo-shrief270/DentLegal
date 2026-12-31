"""The per-request budget (the dentist's credit hold): no call is made unless its worst case still fits."""

from typing import Any

import pytest
from pydantic import BaseModel

from app.core.config import Prices
from app.core.errors import ServiceError
from app.llm.client import Budget, ClaudeClient, LlmCall
from app.llm.runner import StructuredRunner
from app.verify.citations import Verification
from tests.conftest import FakeAnthropic, message

CALL = LlmCall(system="rules", messages=[{"role": "user", "content": "q"}], schema={"type": "object"}, effort="low", max_tokens=8000)
ONE_CALL = 0.01232  # (1200 × 4 + 2000 × 0.20 + 300 × 20) / 1e6 × 1.1, see test_llm_client


class Answer(BaseModel):
    ok: bool


def claude(responder: Any) -> tuple[ClaudeClient, FakeAnthropic]:
    fake = FakeAnthropic(responder)
    return ClaudeClient(fake, "claude-opus-5-5", "us", True, Prices()), fake


def run(c: ClaudeClient, budget: Budget, verification: Verification | None = None) -> Any:
    return StructuredRunner(c).run(
        system="rules",
        messages=[{"role": "user", "content": "q"}],
        schema={"type": "object"},
        model=Answer,
        effort="low",
        max_tokens=1000,
        verify=lambda _: verification or Verification([], 1.0, 0),
        budget=budget,
    )


def test_worst_cost_prices_all_input_at_the_cache_write_rate_and_the_full_output() -> None:
    c, _ = claude(lambda kw, n: message({"ok": True}))
    assert c.worst_cost(3200, 1000) == pytest.approx((3200 * 5 + 1000 * 20) / 1e6 * 1.1)


def test_max_tokens_retry_is_skipped_when_it_could_exceed_the_budget() -> None:
    c, fake = claude(lambda kw, n: message({"ok": True}, stop_reason="max_tokens"))
    budget = Budget(0.10)  # the 12 000-token retry could cost 0.28
    r = c.run(CALL, budget)
    assert len(fake.calls) == 1 and r.stop_reason == "max_tokens"
    assert budget.spent_usd == pytest.approx(ONE_CALL)


def test_a_retried_row_carries_the_tokens_and_cost_of_both_attempts() -> None:
    c, _ = claude(lambda kw, n: message({"ok": True}, stop_reason="max_tokens" if n == 1 else "end_turn"))
    r = c.run(CALL)
    assert r.usage == {"input_tokens": 2400, "output_tokens": 600, "cache_read_tokens": 4000, "cache_write_tokens": 0}
    assert r.cost_usd == pytest.approx(2 * ONE_CALL)
    assert c._cost(r.usage) == pytest.approx(r.cost_usd)


def test_the_first_call_is_refused_when_even_it_could_exceed_the_budget() -> None:
    c, fake = claude(lambda kw, n: message({"ok": True}))
    with pytest.raises(ServiceError) as err:
        run(c, Budget(0.01))
    assert err.value.status == 402 and err.value.code == "budget_exhausted"
    assert fake.calls == [] and err.value.extra == {"run": {"llm": [], "cost_usd": 0}}


def test_a_validation_retry_that_could_exceed_the_budget_ends_the_run_with_the_spent_calls() -> None:
    c, fake = claude(lambda kw, n: message({"bad": 1}))
    with pytest.raises(ServiceError) as err:
        run(c, Budget(0.04))
    assert err.value.code == "budget_exhausted" and len(fake.calls) == 1
    assert err.value.extra["run"]["cost_usd"] == pytest.approx(ONE_CALL)
    assert len(err.value.extra["run"]["llm"]) == 1


def test_invalid_output_also_reports_what_it_cost() -> None:
    c, _ = claude(lambda kw, n: message({"bad": 1}))
    with pytest.raises(ServiceError) as err:
        run(c, Budget(1.0))
    assert err.value.code == "ai_invalid_output"
    assert err.value.extra["run"]["cost_usd"] == pytest.approx(2 * ONE_CALL)


def test_a_repair_that_could_exceed_the_budget_is_skipped_and_the_result_kept() -> None:
    c, fake = claude(lambda kw, n: message({"ok": True}))
    outcome = run(c, Budget(0.05), Verification([], 0.0, 1))
    assert len(fake.calls) == 1
    assert outcome.parsed == Answer(ok=True) and outcome.repair_skipped and not outcome.repaired


def test_with_room_the_repair_runs_and_the_total_stays_within_the_budget() -> None:
    c, fake = claude(lambda kw, n: message({"ok": True}))
    budget = Budget(0.2)
    outcome = run(c, budget, Verification([], 0.0, 1))
    assert len(fake.calls) == 2 and outcome.repaired
    assert outcome.cost_usd <= 0.2 and budget.spent_usd == pytest.approx(outcome.cost_usd)


def test_no_budget_means_no_cap() -> None:
    c, fake = claude(lambda kw, n: message({"bad": 1}))
    with pytest.raises(ServiceError):
        run(c, Budget())
    assert len(fake.calls) == 2
