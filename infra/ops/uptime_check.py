#!/usr/bin/env python3
"""Uptime monitor for the production hosts, run every 5 minutes by .github/workflows/uptime.yml (docs/runbook.md).

Checks each URL in MONITOR_URLS (with retries), the backend's deep health check when MONITOR_HEALTH_URL is set, and
the TLS certificate of every https host. Posts to ALERT_WEBHOOK_URL only when something changes: a target goes down,
comes back, or a certificate has fewer than TLS_WARN_DAYS days left (once a day per host). The state between runs is
a small JSON file the workflow keeps in the Actions cache. Standard library only.

Environment:
  MONITOR_URLS          one target per line or comma: `name=https://host/path` or just the URL (name = host)
  MONITOR_HEALTH_URL    optional, e.g. https://api.example.com/api/v1/health (expects 200 and {"status": "ok"})
  MONITOR_HEALTH_TOKEN  optional, sent as X-Health-Token
  ALERT_WEBHOOK_URL     optional; without it the alerts are only printed (a notice in the Actions log)
  STATE_FILE            default .uptime-state/state.json
  ATTEMPTS, RETRY_DELAY_S, TIMEOUT_S, TLS_WARN_DAYS   defaults 3, 10, 15, 14

Exit code is 0 whatever the targets' state (a crash is the only failure); `incident=true` in GITHUB_OUTPUT tells the
workflow that this run raised a new problem.
"""

from __future__ import annotations

import http.client
import json
import os
import socket
import ssl
import sys
import time
import urllib.error
import urllib.request
from dataclasses import dataclass
from datetime import UTC, datetime
from pathlib import Path
from typing import Callable
from urllib.parse import urlparse

USER_AGENT = "DentLegal-uptime-monitor/1.0"


@dataclass(frozen=True)
class Target:
    name: str
    url: str
    health: bool = False  # the deep health check: 200 with {"status": "ok"}, else the failing components are named


@dataclass(frozen=True)
class Result:
    ok: bool
    detail: str


# A fetch returns (HTTP status, body text); it raises OSError (URLError, timeouts) when there is no answer.
Fetch = Callable[[str, dict[str, str], float], tuple[int, str]]


def parse_targets(text: str | None) -> list[Target]:
    targets: list[Target] = []
    seen: set[str] = set()
    for raw in (text or "").replace(",", "\n").splitlines():
        entry = raw.strip()
        if not entry or entry.startswith("#"):
            continue
        name, _, url = entry.partition("=") if "=" in entry.split("://", 1)[0] else ("", "", entry)
        url = url.strip()
        parsed = urlparse(url)
        if parsed.scheme not in ("http", "https") or not parsed.netloc:
            raise ValueError(f"not a URL: {entry!r}")
        name = name.strip() or parsed.hostname or url
        if name in seen:
            raise ValueError(f"duplicate target name: {name!r}")
        seen.add(name)
        targets.append(Target(name, url))
    return targets


def http_fetch(url: str, headers: dict[str, str], timeout: float) -> tuple[int, str]:
    request = urllib.request.Request(url, headers={"User-Agent": USER_AGENT, **headers})
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:  # noqa: S310 (https URLs from config)
            return response.status, response.read(65536).decode("utf-8", "replace")
    except urllib.error.HTTPError as e:  # an answer, just not a 2xx
        return e.code, e.read(65536).decode("utf-8", "replace") if e.fp else ""


def judge(target: Target, status: int, body: str) -> Result:
    if target.health:
        try:
            data = json.loads(body)
        except ValueError:
            data = {}
        if status == 200 and isinstance(data, dict) and data.get("status") == "ok":
            return Result(True, "ok")
        checks = data.get("checks") if isinstance(data, dict) else None
        failing = sorted(k for k, v in checks.items() if v != "ok") if isinstance(checks, dict) else []
        return Result(False, f"HTTP {status}" + (f" (fail: {', '.join(failing)})" if failing else ""))
    if 200 <= status < 400:
        return Result(True, f"HTTP {status}")
    return Result(False, f"HTTP {status}")


def check(target: Target, fetch: Fetch, headers: dict[str, str], attempts: int, delay: float, timeout: float,
          sleep: Callable[[float], None] = time.sleep) -> Result:
    """Up on the first good answer; down only when every attempt failed (the last attempt's reason is kept)."""
    result = Result(False, "not checked")
    for attempt in range(max(1, attempts)):
        if attempt:
            sleep(delay)
        try:
            status, body = fetch(target.url, headers, timeout)
            result = judge(target, status, body)
        except (OSError, ValueError, http.client.HTTPException) as e:  # URLError, timeouts, TLS errors, refused
            result = Result(False, type(e).__name__ + (f": {e.reason}" if isinstance(e, urllib.error.URLError) else ""))
        if result.ok:
            return result
    return result


def tls_days_left(host: str, port: int = 443, timeout: float = 10.0, now: datetime | None = None) -> float:
    context = ssl.create_default_context()
    with socket.create_connection((host, port), timeout=timeout) as sock, context.wrap_socket(sock, server_hostname=host) as tls:
        cert = tls.getpeercert()
    expires = datetime.fromtimestamp(ssl.cert_time_to_seconds(str(cert["notAfter"])), UTC)
    return (expires - (now or datetime.now(UTC))).total_seconds() / 86400


def _ago(since: str | None, now: datetime) -> str:
    if not since:
        return ""
    try:
        minutes = int((now - datetime.fromisoformat(since)).total_seconds() // 60)
    except ValueError:
        return ""
    return f"{minutes // 60} ساعة و{minutes % 60} دقيقة" if minutes >= 60 else f"{minutes} دقيقة"


def transitions(state: dict, results: dict[str, tuple[Target, Result]], now: datetime) -> tuple[dict, list[str], bool]:
    """New state, the messages to send, and whether a new incident started. Unknown targets count as up before."""
    previous = state.get("targets", {}) if isinstance(state.get("targets"), dict) else {}
    targets: dict[str, dict] = {}
    messages: list[str] = []
    incident = False
    stamp = now.isoformat(timespec="seconds")
    for name, (target, result) in results.items():
        before = previous.get(name) if isinstance(previous.get(name), dict) else {"up": True}
        was_up = bool(before.get("up", True))
        if result.ok:
            targets[name] = {"up": True, "since": stamp if not was_up else before.get("since", stamp)}
            if not was_up:
                messages.append(f"DentLegal — عاد للعمل: {name} ({target.url}) بعد توقف {_ago(before.get('since'), now)}.")
        else:
            targets[name] = {"up": False, "since": before.get("since", stamp) if not was_up else stamp, "detail": result.detail}
            if was_up:
                incident = True
                messages.append(f"DentLegal — توقف: {name} ({target.url}) لا يستجيب بعد عدة محاولات: {result.detail}.")
    return {**state, "targets": targets}, messages, incident


def tls_messages(state: dict, days_by_host: dict[str, float], warn_days: float, today: str) -> tuple[dict, list[str]]:
    """One warning per host per day while the certificate has fewer than `warn_days` days left."""
    alerted = dict(state.get("tls_alerted", {})) if isinstance(state.get("tls_alerted"), dict) else {}
    messages: list[str] = []
    for host, days in sorted(days_by_host.items()):
        if days < warn_days:
            if alerted.get(host) != today:
                alerted[host] = today
                messages.append(f"DentLegal — شهادة TLS للنطاق {host} تنتهي خلال {max(0, int(days))} يومًا. تحقق من تجديد Caddy (docs/runbook.md).")
        else:
            alerted.pop(host, None)
    return {**state, "tls_alerted": alerted}, messages


def send_webhook(url: str, text: str, timeout: float = 10.0) -> bool:
    request = urllib.request.Request(url, data=json.dumps({"text": text}).encode(), method="POST",
                                     headers={"Content-Type": "application/json", "User-Agent": USER_AGENT})
    try:
        with urllib.request.urlopen(request, timeout=timeout) as response:  # noqa: S310
            return 200 <= response.status < 300
    except (OSError, ValueError) as e:
        print(f"::warning::alert webhook failed: {type(e).__name__}")
        return False


def load_state(path: Path) -> dict:
    try:
        data = json.loads(path.read_text())
        return data if isinstance(data, dict) else {}
    except (OSError, ValueError):
        return {}


def _output(name: str, value: str) -> None:
    out = os.environ.get("GITHUB_OUTPUT")
    if out:
        with open(out, "a") as fh:
            fh.write(f"{name}={value}\n")


def _summary(lines: list[str]) -> None:
    out = os.environ.get("GITHUB_STEP_SUMMARY")
    if out:
        with open(out, "a") as fh:
            fh.write("\n".join(lines) + "\n")


def run(env: dict[str, str], fetch: Fetch = http_fetch, tls: Callable[[str], float] = tls_days_left,
        sleep: Callable[[float], None] = time.sleep, send: Callable[[str, str], bool] = send_webhook,
        now: datetime | None = None) -> int:
    now = now or datetime.now(UTC)
    targets = parse_targets(env.get("MONITOR_URLS"))
    health_url = (env.get("MONITOR_HEALTH_URL") or "").strip()
    if health_url:
        targets.append(Target("deep-health", health_url, health=True))
    _output("incident", "false")
    if not targets:
        print("::notice::MONITOR_URLS is not set: nothing to check (see infra/prod/README.md).")
        return 0

    attempts = int(env.get("ATTEMPTS") or 3)
    delay = float(env.get("RETRY_DELAY_S") or 10)
    timeout = float(env.get("TIMEOUT_S") or 15)
    token = (env.get("MONITOR_HEALTH_TOKEN") or "").strip()
    state_path = Path(env.get("STATE_FILE") or ".uptime-state/state.json")
    state = load_state(state_path)

    results: dict[str, tuple[Target, Result]] = {}
    for target in targets:
        headers = {"X-Health-Token": token} if target.health and token else {}
        results[target.name] = (target, check(target, fetch, headers, attempts, delay, timeout, sleep))

    state, messages, incident = transitions(state, results, now)

    days_by_host: dict[str, float] = {}
    tls_errors: list[str] = []
    for host in sorted({urlparse(t.url).hostname or "" for t in targets if t.url.startswith("https://")} - {""}):
        try:
            days_by_host[host] = tls(host)
        except (OSError, ValueError, KeyError) as e:  # the host check above reports an unreachable host
            tls_errors.append(f"{host}: {type(e).__name__}")
    state, tls_alerts = tls_messages(state, days_by_host, float(env.get("TLS_WARN_DAYS") or 14), now.date().isoformat())
    incident = incident or bool(tls_alerts)
    messages += tls_alerts

    state["checked_at"] = now.isoformat(timespec="seconds")
    state_path.parent.mkdir(parents=True, exist_ok=True)
    state_path.write_text(json.dumps(state, ensure_ascii=False, indent=1))

    webhook = (env.get("ALERT_WEBHOOK_URL") or "").strip()
    for message in messages:
        print(message)
        if webhook:
            send(webhook, message)
    if messages and not webhook:
        print("::notice::ALERT_WEBHOOK_URL is not set: the alerts above were not sent anywhere.")
    if incident:
        _output("incident", "true")

    rows = ["| target | state | detail |", "| --- | --- | --- |"]
    rows += [f"| {n} | {'up' if r.ok else 'DOWN'} | {r.detail} |" for n, (_, r) in results.items()]
    rows += [f"| TLS {h} | {'ok' if d >= float(env.get('TLS_WARN_DAYS') or 14) else 'EXPIRING'} | {int(d)} days left |" for h, d in days_by_host.items()]
    rows += [f"| TLS {e} | unknown | |" for e in tls_errors]
    _summary(["### Uptime", "", *rows])
    for name, (_, result) in results.items():
        print(f"{name}: {'up' if result.ok else 'DOWN'} ({result.detail})")
    return 0


if __name__ == "__main__":
    try:
        sys.exit(run(dict(os.environ)))
    except ValueError as e:  # a bad MONITOR_URLS entry
        print(f"::error::uptime monitor configuration: {e}")
        sys.exit(2)
