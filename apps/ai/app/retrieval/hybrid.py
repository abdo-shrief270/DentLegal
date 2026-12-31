"""Hybrid retrieval with a refusal gate (PROJECT1_PLAN.md §5.5).

explicit article refs + dense (pgvector) + full text (Arabic tsvector) [+ trigram when full text is thin]
→ Reciprocal Rank Fusion → parent articles pulled in → cross-encoder rerank → keep ≥ τ_keep → answerable if best ≥ τ_answer.
The caller passes masked text; this module never sees identifiers.
"""

from __future__ import annotations

import logging
import time
from dataclasses import dataclass, field

from app.core.config import RetrievalParams
from app.retrieval.models import Embedder, Reranker
from app.retrieval.repository import ChunkRepository, ChunkRow
from app.text.normalize import search_text
from app.text.ordinals import find_article_refs

log = logging.getLogger(__name__)


@dataclass(frozen=True)
class RetrievedChunk:
    chunk: ChunkRow
    rerank_score: float
    dense_rank: int | None
    sparse_rank: int | None
    explicit: bool


@dataclass
class RetrievalResult:
    chunks: list[RetrievedChunk]
    best_score: float
    answerable: bool
    explicit_refs: list[str] = field(default_factory=list)
    params: dict[str, float | int | str] = field(default_factory=dict)


def rrf(rankings: list[list[int]], k: int) -> dict[int, float]:
    """Reciprocal Rank Fusion: score(d) = Σ 1 / (k + rank_i(d)), ranks starting at 1."""
    scores: dict[int, float] = {}
    for ranking in rankings:
        for rank, doc in enumerate(ranking, start=1):
            scores[doc] = scores.get(doc, 0.0) + 1.0 / (k + rank)
    return scores


class HybridRetriever:
    def __init__(self, repo: ChunkRepository, embedder: Embedder, reranker: Reranker, params: RetrievalParams) -> None:
        self._repo = repo
        self._embedder = embedder
        self._reranker = reranker
        self._p = params

    def active_source_codes(self) -> set[str]:
        return self._repo.active_source_codes()

    def retrieve(self, masked_query: str, top_k: int, source_codes: list[str] | None = None) -> RetrievalResult:
        """One question, while someone waits (the consultant): scored with `consult_scorer`."""
        return self.retrieve_many([masked_query], masked_query, top_k, source_codes, scorer=self._p.consult_scorer)

    def retrieve_many(
        self,
        queries: list[str],
        rerank_query: str | list[str],
        top_k: int,
        source_codes: list[str] | None = None,
        scorer: str | None = None,
    ) -> RetrievalResult:
        """Several queries (case facts, complaint letter, playbook) fused into one ranking, reranked against `rerank_query`
        (several: each passage keeps its best score). `scorer` defaults to `case_scorer`."""
        p = self._p
        scorer = scorer or p.case_scorer
        dense_scoring = scorer == "dense"
        tau_keep, tau_answer = (p.tau_keep_dense, p.tau_answer_dense) if dense_scoring else (p.tau_keep, p.tau_answer)
        queries = [q for q in queries if q.strip()]
        refs = [r for q in queries for r in find_article_refs(q)]
        refs = list(dict.fromkeys(refs))

        started = time.perf_counter()
        explicit = self._repo.by_article(refs, source_codes)
        vectors = self._embedder.embed(queries)
        embedded = time.perf_counter()
        dense_by_query: list[list[int]] = []
        sparse_by_query: list[list[int]] = []
        rankings: list[list[int]] = []
        for query, vector in zip(queries, vectors, strict=True):
            q_search = search_text(query)
            dense_q = self._repo.dense(vector, p.k_dense, p.hnsw_ef_search, source_codes)
            sparse_q = self._repo.sparse(q_search, p.k_sparse, source_codes)
            dense_by_query.append(dense_q)
            sparse_by_query.append(sparse_q)
            rankings += [dense_q, sparse_q]
            if len(sparse_q) < p.trigram_min_hits:
                rankings.append(self._repo.trigram(q_search, p.k_sparse, p.trigram_threshold, source_codes))
        dense = _best_ranks(dense_by_query)
        sparse = _best_ranks(sparse_by_query)

        fused = rrf(rankings, p.rrf_k)
        for chunk_id in explicit:
            fused[chunk_id] = fused.get(chunk_id, 0.0) + p.explicit_ref_boost
        # A strong regulation paragraph brings its article along (its text gives the rule the paragraph details).
        top_ids = [cid for cid, _ in sorted(fused.items(), key=lambda kv: kv[1], reverse=True)[: p.k_rerank]]
        parents = self._repo.parent_articles(top_ids)
        for regulation_id, article_id in parents.items():
            fused.setdefault(article_id, fused[regulation_id] * 0.9)

        candidates = [cid for cid, _ in sorted(fused.items(), key=lambda kv: (-kv[1], kv[0]))[: p.k_rerank]]
        rows = self._repo.fetch(candidates)
        candidates = [cid for cid in candidates if cid in rows]
        passages = [" › ".join([rows[c].source_title, *rows[c].heading_path]) + "\n" + rows[c].display_text for c in candidates]
        searched = time.perf_counter()
        if dense_scoring:  # the similarity search already computed: no model to run
            similarity = self._repo.similarity(candidates, vectors)
            scores = [similarity.get(cid, 0.0) for cid in candidates]
        else:
            rerank_queries = [rerank_query] if isinstance(rerank_query, str) else rerank_query
            per_query = [self._reranker.score(q, passages) for q in rerank_queries]
            scores = [max(col) for col in zip(*per_query, strict=True)] if passages else []
        reranked = time.perf_counter()
        timings = {
            "embed_ms": round((embedded - started) * 1000),
            "search_ms": round((searched - embedded) * 1000),
            "rerank_ms": round((reranked - searched) * 1000),
        }
        log.info("retrieval %s candidates=%d", " ".join(f"{k}={v}" for k, v in timings.items()), len(candidates))

        dense_rank = dense
        sparse_rank = sparse
        explicit_set = set(explicit)
        ranked = sorted(zip(candidates, scores, strict=True), key=lambda cs: (-cs[1], cs[0]))
        score_of = dict(ranked)
        kept_ids = [cid for cid, score in ranked if score >= tau_keep or cid in explicit_set]  # a named article is always shown
        # A kept regulation paragraph keeps its parent article right after it (the article states the rule it details).
        with_parents: list[int] = []
        for cid in kept_ids:
            if cid not in with_parents:
                with_parents.append(cid)
            parent = parents.get(cid)
            if parent is not None and parent in rows and parent not in with_parents:
                with_parents.append(parent)
        kept = [
            RetrievedChunk(rows[cid], score_of[cid], dense_rank.get(cid), sparse_rank.get(cid), cid in explicit_set) for cid in with_parents
        ][:top_k]

        best = ranked[0][1] if ranked else 0.0
        return RetrievalResult(
            chunks=kept,
            best_score=best,
            answerable=best >= tau_answer or bool(explicit_set & {c.chunk.id for c in kept}),
            explicit_refs=[r.paragraph_ref or str(r.article_no) for r in refs],
            params={
                "k_dense": p.k_dense,
                "k_sparse": p.k_sparse,
                "k_rerank": p.k_rerank,
                "rrf_k": p.rrf_k,
                "scorer": scorer,
                "tau_keep": tau_keep,
                "tau_answer": tau_answer,
                "rerank_max_tokens": p.rerank_max_tokens,
                **timings,
            },
        )


def _best_ranks(rankings: list[list[int]]) -> dict[int, int]:
    """For logging: a chunk's best (lowest) rank across the queries."""
    best: dict[int, int] = {}
    for ranking in rankings:
        for rank, cid in enumerate(ranking, start=1):
            best[cid] = min(best.get(cid, rank), rank)
    return best
