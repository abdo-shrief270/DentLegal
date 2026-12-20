"""Settings from environment variables (prefix AI_) plus config/retrieval.yaml."""

from __future__ import annotations

import os
from functools import lru_cache
from pathlib import Path
from typing import Any, Literal

import yaml
from pydantic import BaseModel, Field, SecretStr
from pydantic_settings import BaseSettings, SettingsConfigDict

CONFIG_DIR = Path(__file__).resolve().parents[2] / "config"


class RetrievalParams(BaseModel):
    """Retrieval knobs (PROJECT1_PLAN.md §5.5). Calibrated in S2.2 and S8.3; kept in config/retrieval.yaml."""

    k_dense: int = 30
    k_sparse: int = 30
    k_rerank: int = 30
    rrf_k: int = 60
    explicit_ref_boost: float = 0.05
    trigram_min_hits: int = 5
    trigram_threshold: float = 0.2
    tau_keep: float = 0.20
    tau_answer: float = 0.35
    top_consult: int = 10
    # Reranker input per passage (title › headings + text), in tokens. The cross-encoder runs on CPU: its time grows with
    # k_rerank × this, so both are kept small (about 2 s per 500-token passage on the production VPS).
    rerank_max_tokens: int = 256
    # How candidates are scored. `cross_encoder`: the reranker model (best, but ~2 s per passage on the production CPU);
    # `dense`: the query↔passage cosine similarity pgvector already has (milliseconds). The consultant answers while the
    # dentist waits, so it uses `dense`; the case pipeline runs in a background job and keeps the cross-encoder.
    consult_scorer: Literal["cross_encoder", "dense"] = "dense"
    case_scorer: Literal["cross_encoder", "dense"] = "cross_encoder"
    # Thresholds on the cosine similarity when scoring is `dense` (bge-m3); tau_keep / tau_answer are the cross-encoder's.
    tau_keep_dense: float = 0.40
    tau_answer_dense: float = 0.55
    top_case: int = 15
    hnsw_ef_search: int = 100


class Prices(BaseModel):
    """USD per million tokens at list price, for ai_runs.cost_usd (§5.13). Defaults: claude-opus-5-5."""

    input: float = 4.0
    output: float = 20.0
    cache_write_5m: float = 5.0
    cache_read: float = 0.20
    us_geo_multiplier: float = 1.1
    # Models priced by prompt length (Claude Haiku 5.5): above this many input tokens the `long` prices apply.
    long_threshold: int | None = None
    long: Prices | None = None

    def for_prompt(self, input_tokens: int) -> Prices:
        return self.long if self.long is not None and self.long_threshold is not None and input_tokens > self.long_threshold else self


Effort = Literal["low", "medium", "high", "xhigh", "max"]
EFFORTS: tuple[str, ...] = ("low", "medium", "high", "xhigh", "max")


class ModelSpec(BaseModel):
    label: str
    prices: Prices
    # Server-side refusal fallback ("default" routing). Claude Haiku 5.5 has none.
    fallbacks: bool = True


# The models an admin can pick per route (Laravel keeps the same ids in config/dentlegal.php). Prices from
# platform.claude.com/docs/en/about-claude/pricing, checked 9 Dec 2026; update both when Anthropic changes them.
MODELS: dict[str, ModelSpec] = {
    "claude-opus-5-5": ModelSpec(label="Claude Opus 5.5", prices=Prices(input=4.0, output=20.0, cache_write_5m=5.0, cache_read=0.20)),
    "claude-fable-5-2": ModelSpec(label="Claude Fable 5.2", prices=Prices(input=8.0, output=40.0, cache_write_5m=10.0, cache_read=0.20)),
    "claude-sonnet-5-5": ModelSpec(label="Claude Sonnet 5.5", prices=Prices(input=2.0, output=10.0, cache_write_5m=2.5, cache_read=0.10)),
    "claude-haiku-5-5": ModelSpec(
        label="Claude Haiku 5.5",
        prices=Prices(
            input=0.10,
            output=0.50,
            cache_write_5m=0.125,
            cache_read=0.01,
            long_threshold=100_000,
            long=Prices(input=0.50, output=2.50, cache_write_5m=0.625, cache_read=0.05),
        ),
        fallbacks=False,
    ),
}


class Playbooks(BaseModel):
    """Fixed retrieval queries per case type and claim type (config/playbooks.yaml)."""

    common: list[str] = Field(default_factory=list)
    case_type: dict[str, list[str]] = Field(default_factory=dict)
    claim_type: dict[str, list[str]] = Field(default_factory=dict)

    def queries(self, case_type: str, claim_type: str) -> list[str]:
        return [*self.common, *self.case_type.get(case_type, []), *self.claim_type.get(claim_type, [])]


class Settings(BaseSettings):
    model_config = SettingsConfigDict(env_prefix="AI_", env_file=".env", extra="ignore")

    env: Literal["local", "testing", "staging", "production"] = "local"
    service_token: SecretStr = SecretStr("")
    # Key for the hashes in the masking placeholder state. Same value on every ai-svc worker.
    masking_secret: SecretStr = SecretStr("")
    # Error tracking (§8.6, D14): a Sentry or GlitchTip DSN; empty turns it off. `release` is set by the deploy.
    error_tracking_dsn: SecretStr = SecretStr("")
    release: str = ""
    database_url: str = "postgresql://dentlegal:dentlegal@127.0.0.1:5432/dentlegal"

    # Models (§5.4). "hashing"/"lexical" are deterministic stand-ins for tests and local work without the weights.
    embedder: Literal["bge-m3", "hashing"] = "bge-m3"
    reranker: Literal["bge-reranker-v2-m3", "lexical"] = "bge-reranker-v2-m3"
    # Arabic NER for masking (§5.10, layer 4). "none" is refused outside local/testing: masking fails closed.
    ner: Literal["camel", "none"] = "camel"
    ocr_languages: str = "ara+eng"

    # Claude (§5.6). The API key is read by the SDK from ANTHROPIC_API_KEY.
    # Defaults per route; the admin's choice in the dashboard comes with each request (`llm`) and wins.
    anthropic_model: str = "claude-opus-5-5"
    # "us" pins inference to the US at 1.1x the price; "global" lets Anthropic route it (standard price).
    inference_geo: Literal["us", "global"] = "global"
    use_fallbacks: bool = True
    anthropic_max_retries: int = 3
    consult_effort: Effort = "low"
    consult_max_tokens: int = 8000
    # Consultant query rewriting: a small, fast model rewords the question into this many search queries, searched
    # together with the question itself (0 turns it off).
    consult_query_variants: int = 4
    rewrite_model: str = "claude-haiku-5-5"
    rewrite_effort: Effort = "low"
    rewrite_max_tokens: int = 2000
    analysis_effort: Effort = "high"
    draft_effort: Effort = "high"
    transcribe_effort: Effort = "low"
    case_max_tokens: int = 32000
    # Bundles above this are refused (bundle_too_large), never truncated (§5.6 size guard).
    case_bundle_max_tokens: int = 150_000

    prices: Prices = Field(default_factory=Prices)
    retrieval: RetrievalParams = Field(default_factory=lambda: load_retrieval_params())
    playbooks: Playbooks = Field(default_factory=lambda: load_playbooks())

    def is_test_like(self) -> bool:
        return self.env in ("local", "testing")

    def check_production_safety(self) -> None:
        """Stand-in models and disabled NER are for local work and tests only; refuse to start with them elsewhere."""
        if self.is_test_like():
            return
        problems = []
        if self.embedder != "bge-m3" or self.reranker != "bge-reranker-v2-m3":
            problems.append("stand-in embedding/reranking models")
        if self.ner != "camel":
            problems.append("NER disabled (masking would not be complete)")
        for name, secret in (("AI_SERVICE_TOKEN", self.service_token), ("AI_MASKING_SECRET", self.masking_secret)):
            value = secret.get_secret_value()
            if len(value) < 32 or "change-me" in value:
                problems.append(f"{name} missing, a placeholder, or shorter than 32 characters")
        if problems:
            raise RuntimeError(f"unsafe configuration for {self.env}: " + "; ".join(problems))


def load_retrieval_params(path: Path | None = None) -> RetrievalParams:
    path = path or CONFIG_DIR / "retrieval.yaml"
    values: dict[str, Any] = (yaml.safe_load(path.read_text(encoding="utf-8")) or {}) if path.exists() else {}
    # AI_RETRIEVAL_<FIELD> overrides the file, so a knob can be tuned on a server without a release.
    for name in RetrievalParams.model_fields:
        env = os.environ.get(f"AI_RETRIEVAL_{name.upper()}")
        if env is not None:
            values[name] = env
    return RetrievalParams.model_validate(values)


def load_playbooks(path: Path | None = None) -> Playbooks:
    path = path or CONFIG_DIR / "playbooks.yaml"
    if not path.exists():
        return Playbooks()
    return Playbooks.model_validate(yaml.safe_load(path.read_text(encoding="utf-8")) or {})


@lru_cache
def get_settings() -> Settings:
    return Settings()
