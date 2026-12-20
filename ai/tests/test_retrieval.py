from typing import Any

import psycopg

from app.core.config import RetrievalParams
from app.retrieval.hybrid import HybridRetriever, rrf
from app.retrieval.models import HashingEmbedder, LexicalReranker
from app.retrieval.repository import ChunkRepository


def retriever(conn: psycopg.Connection[Any], **overrides: Any) -> HybridRetriever:
    params = RetrievalParams(**{"consult_scorer": "cross_encoder", **overrides})
    return HybridRetriever(ChunkRepository(conn), HashingEmbedder(), LexicalReranker(), params)


class ExplodingReranker(LexicalReranker):
    def score(self, query: str, passages: list[str]) -> list[float]:
        raise AssertionError("dense scoring must not run the reranker")


def test_rrf_rewards_agreement_between_rankings() -> None:
    scores = rrf([[1, 2, 3], [2, 3, 1]], k=60)
    assert max(scores, key=lambda d: scores[d]) == 2


def test_consent_question_finds_the_consent_article_and_regulation(conn: psycopg.Connection[Any]) -> None:
    result = retriever(conn).retrieve("هل يجب الحصول على موافقة المريض المكتوبة قبل الإجراء؟", 8)
    keys = [rc.chunk.chunk_key for rc in result.chunks]
    assert result.answerable
    assert keys[0] in ("HPPL:1440:A19", "HPPL:1440:R19-1")
    assert {"HPPL:1440:A19", "HPPL:1440:R19-1"} <= set(keys)


def test_explicitly_named_article_is_always_returned(conn: psycopg.Connection[Any]) -> None:
    result = retriever(conn).retrieve("ماذا تنص المادة 41؟", 8)
    hit = next(rc for rc in result.chunks if rc.chunk.chunk_key == "HPPL:1440:A41")
    assert hit.explicit
    assert result.answerable
    assert result.explicit_refs == ["41"]


def test_archived_versions_are_never_retrieved(conn: psycopg.Connection[Any]) -> None:
    result = retriever(conn, tau_keep=0.0).retrieve("التعويض عن الخطأ المهني المادة 27", 15)
    keys = {rc.chunk.chunk_key for rc in result.chunks}
    assert "HPPL:1440:A27" in keys
    assert "HPPL:1426:A27" not in keys


def test_out_of_scope_questions_are_not_answerable(conn: psycopg.Connection[Any]) -> None:
    result = retriever(conn).retrieve("ما هو سعر الذهب اليوم في الأسواق؟", 8)
    assert not result.answerable
    assert result.best_score < RetrievalParams().tau_answer


def test_source_filter(conn: psycopg.Connection[Any]) -> None:
    result = retriever(conn, tau_keep=0.0).retrieve("تعقيم الأدوات في عيادة الأسنان", 8, ["DENTAL_SVC_REG"])
    assert {rc.chunk.source_code for rc in result.chunks} == {"DENTAL_SVC_REG"}


def test_each_step_is_timed(conn: psycopg.Connection[Any]) -> None:
    params = retriever(conn).retrieve("هل يجب الحصول على موافقة المريض المكتوبة قبل الإجراء؟", 8).params
    assert {"embed_ms", "search_ms", "rerank_ms"} <= params.keys()
    assert all(isinstance(params[k], int) and params[k] >= 0 for k in ("embed_ms", "search_ms", "rerank_ms"))


def test_retrieval_knobs_can_be_tuned_from_the_environment(monkeypatch: Any) -> None:
    from app.core.config import load_retrieval_params

    monkeypatch.delenv("AI_RETRIEVAL_CONSULT_SCORER", raising=False)
    defaults = load_retrieval_params()
    assert (defaults.k_rerank, defaults.consult_scorer, defaults.case_scorer) == (12, "dense", "cross_encoder")
    monkeypatch.setenv("AI_RETRIEVAL_K_RERANK", "8")
    monkeypatch.setenv("AI_RETRIEVAL_RERANK_MAX_TOKENS", "192")
    params = load_retrieval_params()
    assert (params.k_rerank, params.rerank_max_tokens, params.top_consult) == (8, 192, 10)


def test_dense_scoring_uses_the_similarity_search_and_no_model(conn: psycopg.Connection[Any]) -> None:
    params = RetrievalParams(consult_scorer="dense", tau_keep_dense=0.0, tau_answer_dense=0.0)
    dense = HybridRetriever(ChunkRepository(conn), HashingEmbedder(), ExplodingReranker(), params)
    result = dense.retrieve("هل يجب الحصول على موافقة المريض المكتوبة قبل الإجراء؟", 8)
    assert result.params["scorer"] == "dense" and result.params["rerank_ms"] >= 0
    assert result.answerable and "HPPL:1440:A19" in {rc.chunk.chunk_key for rc in result.chunks}
    assert all(-1.0 <= rc.rerank_score <= 1.0 for rc in result.chunks)


def test_dense_scoring_refuses_below_its_own_threshold(conn: psycopg.Connection[Any]) -> None:
    params = RetrievalParams(consult_scorer="dense", tau_answer_dense=1.01)
    dense = HybridRetriever(ChunkRepository(conn), HashingEmbedder(), ExplodingReranker(), params)
    result = dense.retrieve("هل يجب الحصول على موافقة المريض المكتوبة قبل الإجراء؟", 8)
    assert not result.answerable and result.params["tau_answer"] == 1.01


def test_the_case_pipeline_keeps_the_cross_encoder(conn: psycopg.Connection[Any]) -> None:
    result = retriever(conn, consult_scorer="dense").retrieve_many(["موافقة المريض"], "موافقة المريض", 8)
    assert result.params["scorer"] == "cross_encoder"
