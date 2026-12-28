"""Unit tests for uptime_check.py (run: python3 -m unittest discover -s infra/ops -p 'test_*.py'). No network."""

from __future__ import annotations

import json
import os
import sys
import tempfile
import unittest
import urllib.error
from datetime import UTC, datetime, timedelta
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))

import uptime_check as uc  # noqa: E402

NOW = datetime(2026, 12, 28, 10, 0, tzinfo=UTC)


class FakeHttp:
    """Answers per URL from a list of (status, body) or exceptions, one per call; the last one repeats."""

    def __init__(self, answers: dict[str, list]):
        self.answers = answers
        self.calls: list[tuple[str, dict]] = []

    def __call__(self, url: str, headers: dict[str, str], timeout: float) -> tuple[int, str]:
        self.calls.append((url, headers))
        queue = self.answers[url]
        answer = queue.pop(0) if len(queue) > 1 else queue[0]
        if isinstance(answer, Exception):
            raise answer
        return answer


class ParseTargetsTest(unittest.TestCase):
    def test_names_urls_commas_lines_and_comments(self):
        targets = uc.parse_targets("api=https://api.example.test/up, https://portal.example.test/\n# off\n\nsite = https://example.test/?a=b")
        self.assertEqual([(t.name, t.url) for t in targets], [
            ("api", "https://api.example.test/up"), ("portal.example.test", "https://portal.example.test/"), ("site", "https://example.test/?a=b"),
        ])
        self.assertEqual(uc.parse_targets(None), [])

    def test_bad_entries_are_rejected(self):
        with self.assertRaises(ValueError):
            uc.parse_targets("api=ftp://x")
        with self.assertRaises(ValueError):
            uc.parse_targets("a=https://x.test, a=https://y.test")


class CheckTest(unittest.TestCase):
    def test_retries_then_up(self):
        target = uc.Target("api", "https://api.test/up")
        http = FakeHttp({target.url: [urllib.error.URLError("refused"), (502, ""), (200, "ok")]})
        sleeps: list[float] = []
        result = uc.check(target, http, {}, attempts=3, delay=5, timeout=1, sleep=sleeps.append)
        self.assertTrue(result.ok)
        self.assertEqual(len(http.calls), 3)
        self.assertEqual(sleeps, [5, 5])

    def test_down_after_all_attempts_keeps_the_last_reason(self):
        target = uc.Target("api", "https://api.test/up")
        result = uc.check(target, FakeHttp({target.url: [TimeoutError("slow"), (503, "")]}), {}, 3, 0, 1, sleep=lambda _: None)
        self.assertEqual(result, uc.Result(False, "HTTP 503"))

    def test_redirects_count_as_up(self):
        self.assertTrue(uc.judge(uc.Target("s", "https://s.test/"), 301, "").ok)

    def test_deep_health_needs_status_ok_and_names_failing_components(self):
        target = uc.Target("deep-health", "https://api.test/api/v1/health", health=True)
        self.assertTrue(uc.judge(target, 200, '{"status":"ok","checks":{"db":"ok"}}').ok)
        down = uc.judge(target, 503, json.dumps({"status": "fail", "checks": {"db": "ok", "redis": "fail", "queue": "fail"}}))
        self.assertEqual(down, uc.Result(False, "HTTP 503 (fail: queue, redis)"))
        self.assertEqual(uc.judge(target, 401, "nope"), uc.Result(False, "HTTP 401"))
        self.assertFalse(uc.judge(target, 200, "<html>").ok)


class TransitionsTest(unittest.TestCase):
    T = uc.Target("api", "https://api.test/up")

    def results(self, ok: bool):
        return {"api": (self.T, uc.Result(ok, "HTTP 200" if ok else "HTTP 502"))}

    def test_first_run_up_is_quiet_and_down_alerts(self):
        state, messages, incident = uc.transitions({}, self.results(True), NOW)
        self.assertEqual((messages, incident), ([], False))
        self.assertTrue(state["targets"]["api"]["up"])
        _, messages, incident = uc.transitions({}, self.results(False), NOW)
        self.assertTrue(incident)
        self.assertIn("توقف: api", messages[0])

    def test_alerts_only_on_change_and_reports_the_downtime(self):
        state, messages, incident = uc.transitions({}, self.results(False), NOW)
        state, messages, incident = uc.transitions(state, self.results(False), NOW + timedelta(minutes=5))
        self.assertEqual((messages, incident), ([], False))  # still down: no repeat
        self.assertEqual(state["targets"]["api"]["since"], NOW.isoformat(timespec="seconds"))
        state, messages, incident = uc.transitions(state, self.results(True), NOW + timedelta(minutes=75))
        self.assertFalse(incident)
        self.assertIn("عاد للعمل: api", messages[0])
        self.assertIn("1 ساعة و15 دقيقة", messages[0])
        _, messages, _ = uc.transitions(state, self.results(True), NOW + timedelta(minutes=80))
        self.assertEqual(messages, [])

    def test_tls_warns_once_a_day_and_resets_after_renewal(self):
        state, messages = uc.tls_messages({}, {"api.test": 9.5, "portal.test": 60}, 14, "2026-12-28")
        self.assertEqual(len(messages), 1)
        self.assertIn("api.test", messages[0])
        self.assertIn("9 يومًا", messages[0])
        state, messages = uc.tls_messages(state, {"api.test": 9.4}, 14, "2026-12-28")
        self.assertEqual(messages, [])
        state, messages = uc.tls_messages(state, {"api.test": 8.4}, 14, "2026-12-29")
        self.assertEqual(len(messages), 1)
        state, messages = uc.tls_messages(state, {"api.test": 89}, 14, "2026-12-30")
        self.assertEqual((messages, state["tls_alerted"]), ([], {}))


class RunTest(unittest.TestCase):
    def setUp(self):
        self.dir = tempfile.TemporaryDirectory()
        self.addCleanup(self.dir.cleanup)
        self.out = Path(self.dir.name) / "output"
        self.summary = Path(self.dir.name) / "summary"
        os.environ["GITHUB_OUTPUT"] = str(self.out)
        os.environ["GITHUB_STEP_SUMMARY"] = str(self.summary)
        self.addCleanup(os.environ.pop, "GITHUB_OUTPUT")
        self.addCleanup(os.environ.pop, "GITHUB_STEP_SUMMARY")
        self.sent: list[tuple[str, str]] = []

    def env(self, **extra):
        return {"MONITOR_URLS": "api=https://api.test/up,site=https://site.test/", "STATE_FILE": f"{self.dir.name}/s/state.json",
                "ATTEMPTS": "2", "RETRY_DELAY_S": "0", **extra}

    def run_once(self, env, answers, tls_days=90.0, now=NOW):
        http = FakeHttp(answers)
        code = uc.run(env, fetch=http, tls=lambda host: tls_days, sleep=lambda _: None,
                      send=lambda url, text: self.sent.append((url, text)) or True, now=now)
        return code, http

    def test_no_targets_is_a_notice_not_a_failure(self):
        code, _ = self.run_once({"STATE_FILE": f"{self.dir.name}/x.json"}, {})
        self.assertEqual(code, 0)
        self.assertIn("incident=false", self.out.read_text())

    def test_down_alert_then_quiet_then_recovery_with_the_webhook(self):
        env = self.env(ALERT_WEBHOOK_URL="https://hooks.test/x")
        code, _ = self.run_once(env, {"https://api.test/up": [(502, "")], "https://site.test/": [(200, "")]})
        self.assertEqual(code, 0)
        self.assertEqual(len(self.sent), 1)
        self.assertEqual(self.sent[0][0], "https://hooks.test/x")
        self.assertIn("incident=true", self.out.read_text())
        self.assertIn("| api | DOWN | HTTP 502 |", self.summary.read_text())

        self.out.write_text("")
        self.run_once(env, {"https://api.test/up": [(502, "")], "https://site.test/": [(200, "")]}, now=NOW + timedelta(minutes=5))
        self.assertEqual(len(self.sent), 1)
        self.assertNotIn("incident=true", self.out.read_text())

        self.run_once(env, {"https://api.test/up": [(200, "")], "https://site.test/": [(200, "")]}, now=NOW + timedelta(minutes=10))
        self.assertEqual(len(self.sent), 2)
        self.assertIn("عاد للعمل", self.sent[1][1])

    def test_without_the_webhook_nothing_is_sent_and_the_run_still_succeeds(self):
        code, _ = self.run_once(self.env(), {"https://api.test/up": [urllib.error.URLError("x")], "https://site.test/": [(200, "")]})
        self.assertEqual((code, self.sent), (0, []))

    def test_deep_health_gets_the_token_and_tls_is_checked_per_host(self):
        env = self.env(MONITOR_HEALTH_URL="https://api.test/api/v1/health", MONITOR_HEALTH_TOKEN="t0ken", ALERT_WEBHOOK_URL="https://hooks.test/x")
        _, http = self.run_once(env, {"https://api.test/up": [(200, "")], "https://site.test/": [(200, "")],
                                      "https://api.test/api/v1/health": [(200, '{"status":"ok"}')]}, tls_days=5)
        self.assertIn(("https://api.test/api/v1/health", {"X-Health-Token": "t0ken"}), http.calls)
        self.assertIn(("https://api.test/up", {}), http.calls)  # the token only goes to the health check
        self.assertEqual(len(self.sent), 2)  # api.test and site.test certificates
        self.assertTrue(all("TLS" in text for _, text in self.sent))

    def test_a_corrupt_state_file_starts_fresh(self):
        state = Path(self.dir.name) / "s" / "state.json"
        state.parent.mkdir(parents=True)
        state.write_text("{not json")
        code, _ = self.run_once(self.env(), {"https://api.test/up": [(200, "")], "https://site.test/": [(200, "")]})
        self.assertEqual(code, 0)
        self.assertTrue(json.loads(state.read_text())["targets"]["api"]["up"])


if __name__ == "__main__":
    unittest.main()
