"""Live answer text while Claude is still writing (enhancement: the app shows the answer as it is written).

The consultant answers in JSON (ConsultAnswer). While it streams, the raw JSON is incomplete; this pulls out the
paragraph texts written so far — every `"text": "..."` value, the last one possibly unterminated — and decodes
their escapes. Citation quotes use the key `quote`, so they never show. The preview is plain text with no
citations: the verified answer replaces it when the run ends.
"""

from __future__ import annotations

import json
import re
import time
from collections.abc import Callable

_TEXT_KEY = re.compile(r'"text"\s*:\s*"')


def paragraphs_so_far(raw: str) -> list[str]:
    out: list[str] = []
    for m in _TEXT_KEY.finditer(raw):
        i, chars = m.end(), []
        closed = False
        while i < len(raw):
            ch = raw[i]
            if ch == "\\":
                if i + 1 >= len(raw):
                    break  # escape cut in half: wait for the next delta
                if raw[i + 1] == "u":
                    if i + 6 > len(raw):
                        break
                    chars.append(raw[i : i + 6])
                    i += 6
                    continue
                chars.append(raw[i : i + 2])
                i += 2
                continue
            if ch == '"':
                closed = True
                break
            chars.append(ch)
            i += 1
        try:
            text = json.loads('"' + "".join(chars) + '"')
        except json.JSONDecodeError:  # pragma: no cover - a lone surrogate half; skip until it completes
            text = ""
        if text.strip():
            out.append(text.strip())
        if not closed:
            break
    return out


class PartialText:
    """Feeds on text deltas; calls `emit` with the joined paragraphs at most every `interval` seconds."""

    def __init__(self, emit: Callable[[str], None], interval: float = 0.4) -> None:
        self._emit = emit
        self._interval = interval
        self._raw: list[str] = []
        self._last_at = 0.0
        self._last_text = ""

    def start(self) -> None:
        """A new attempt (the schema retry) starts from nothing."""
        self._raw = []

    def feed(self, delta: str) -> None:
        self._raw.append(delta)
        now = time.monotonic()
        if now - self._last_at >= self._interval and self.flush():
            self._last_at = now

    def flush(self) -> bool:
        """Emits the current text if it changed; True when something was sent."""
        text = "\n\n".join(paragraphs_so_far("".join(self._raw)))
        if not text or text == self._last_text:
            return False
        self._last_text = text
        self._emit(text)
        return True
