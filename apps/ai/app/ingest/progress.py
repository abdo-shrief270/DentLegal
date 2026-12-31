"""Indexing progress, written on the version row while ai-svc works so the admin dashboard can show it.

Laravel calls /v1/kb/ingest as one long request and only learns the outcome at the end; this is the only way the
dashboard sees anything in between. Writes go through their own short pooled connection (autocommit), at most every
`min_interval` seconds per stage, and never fail the ingestion.
"""

from __future__ import annotations

import logging
import time
from collections.abc import Callable
from typing import Any

from psycopg.types.json import Jsonb
from psycopg_pool import ConnectionPool

log = logging.getLogger(__name__)

# stage, done, total. Stages: pages (reading the PDF), batch (waiting for a Message Batches transcription),
# embedding, saving.
Progress = Callable[[str, int, int], None]


def no_progress(_stage: str, _done: int, _total: int) -> None:
    return None


class VersionProgress:
    def __init__(self, pool: ConnectionPool[Any], version_id: str, min_interval: float = 1.5) -> None:
        self._pool = pool
        self._version_id = version_id
        self._min_interval = min_interval
        self._stage = ""
        self._last = 0.0

    def __call__(self, stage: str, done: int, total: int) -> None:
        now = time.monotonic()
        if stage == self._stage and done < total and now - self._last < self._min_interval:
            return
        self._stage, self._last = stage, now
        try:
            with self._pool.connection() as conn:
                conn.execute(
                    "UPDATE knowledge_source_versions SET progress = %s WHERE id = %s AND status = 'processing'",
                    [Jsonb({"stage": stage, "done": done, "total": total}), self._version_id],
                )
        except Exception:  # progress is a convenience: the ingestion goes on without it
            log.warning("could not record ingestion progress", exc_info=True)
