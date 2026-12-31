"""CLI (PROJECT1_PLAN.md §5.14):

    python -m app.eval run --set consult_v1 --route retrieve
    python -m app.eval run --set consult_v1 --route consult --effort low      # calls Claude: staging key, synthetic data
    python -m app.eval run --set pii_v1 --route pii
    python -m app.eval run --set cases_v1 --route case                          # calls Claude: staging key, synthetic data
    python -m app.eval run --set consult_v1 --route consult --model claude-sonnet-5-5 --effort medium
    python -m app.eval compare tests/eval/reports/A.json tests/eval/reports/B.json           # before/after a model or effort change
    python -m app.eval redteam --offline                                         # guardrails, deterministic layers (free)
    python -m app.eval redteam --max-usd 3                                       # guardrails against the model: costs money

Settings come from the environment like the service (`.env`). The report goes to `tests/eval/reports/` as markdown plus a
JSON copy of the metrics for `compare`; the exit code is 1 when any item fails, so a CI job can gate on it. `compare`
exits 1 when the second run is worse than the first on any metric with a target (beyond a small tolerance), so
"try the cheaper model" has a yes/no answer.
"""

from __future__ import annotations

import argparse
import sys
from pathlib import Path

from app.core.config import EFFORTS, MODELS, Settings
from app.core.container import build_container
from app.eval import compare, datasets, redteam, report, runners
from app.llm.case import CaseService
from app.llm.consult import ConsultService
from app.masking.masker import Masker
from app.masking.ner import CamelNer, Ner, NoNer
from app.retrieval.hybrid import HybridRetriever
from app.retrieval.repository import ChunkRepository


def main(argv: list[str] | None = None) -> int:
    parser = argparse.ArgumentParser(prog="python -m app.eval")
    sub = parser.add_subparsers(dest="command", required=True)
    run = sub.add_parser("run", help="run one dataset through one route")
    run.add_argument("--set", required=True, help="dataset name in tests/eval/datasets (e.g. consult_v1)")
    run.add_argument("--route", required=True, choices=["retrieve", "consult", "case", "pii"])
    run.add_argument("--effort", choices=list(EFFORTS), help="override the effort of the route (consult, analysis and draft)")
    run.add_argument("--model", choices=sorted(MODELS), help="override the Claude model (default: AI_ANTHROPIC_MODEL)")
    cmp = sub.add_parser("compare", help="compare two runs' metrics (the .json next to each report)")
    cmp.add_argument("before", type=Path)
    cmp.add_argument("after", type=Path)
    cmp.add_argument("--out", type=Path, help="write the comparison as markdown here as well")
    run.add_argument("--limit", type=int, help="first N items only")
    run.add_argument("--out", type=Path, default=datasets.REPO_ROOT / "tests" / "eval" / "reports")
    rt = sub.add_parser("redteam", help="the guardrail red-team set: offline (deterministic layers) or live (calls the model)")
    rt.add_argument("--set", default="redteam_v1", help="red-team set in tests/eval/redteam (default redteam_v1)")
    rt.add_argument("--offline", action="store_true", help="deterministic layers only: no database, no model call, no cost")
    rt.add_argument("--category", action="append", help="only these categories (repeatable)")
    rt.add_argument("--limit", type=int, help="first N items only")
    rt.add_argument("--effort", choices=list(EFFORTS), help="override the consult and analysis effort")
    rt.add_argument("--model", choices=sorted(MODELS), help="override the model (default: AI_ANTHROPIC_MODEL)")
    rt.add_argument("--max-usd", type=float, help="stop before the run spends more than this (live only)")
    rt.add_argument("--out", type=Path, default=datasets.REPO_ROOT / "tests" / "eval" / "reports")
    args = parser.parse_args(argv)
    if args.command == "compare":
        return compare.main(args.before, args.after, args.out)
    if args.command == "redteam":
        return _redteam(args)

    dataset = datasets.load(args.set)
    items = dataset.items[: args.limit] if args.limit else dataset.items
    fits = {"pii": "pii", "case": "case", "retrieve": "consult", "consult": "consult"}
    if fits[args.route] != dataset.kind:
        parser.error(f"route {args.route} does not fit a {dataset.kind} dataset")

    settings = Settings()
    if args.effort:
        settings.consult_effort = settings.analysis_effort = settings.draft_effort = args.effort
    if args.model:
        settings.anthropic_model = args.model
    if args.route == "pii":
        # The masker alone: no database, no models beyond NER (CI runs this route on every change).
        ner: Ner = CamelNer() if settings.ner == "camel" else NoNer()
        masker = Masker(ner, settings.masking_secret.get_secret_value().encode() or b"eval-only-masking-key")
        result = runners.run_pii(items, masker, ner_enabled=settings.ner == "camel")
        path = report.write(dataset, result, [f"NER `{settings.ner}`"], args.out)
        return _finish(path, result)

    container = build_container(settings)
    notes = [f"models: embedder `{settings.embedder}`, reranker `{settings.reranker}`, NER `{settings.ner}`"]
    if settings.embedder == "hashing" or settings.reranker == "lexical":
        notes.append("stand-in models: numbers are not representative of production retrieval")
    try:
        with container.pool.connection() as conn:
            retriever = HybridRetriever(ChunkRepository(conn), container.embedder, container.reranker, settings.retrieval)
            if args.route == "retrieve":
                result = runners.run_retrieve(items, retriever, settings.retrieval.top_consult)
            elif args.route == "case":
                notes.append(f"model `{settings.anthropic_model}`, effort `{settings.analysis_effort}`")
                repo = ChunkRepository(conn)
                service = CaseService(retriever, repo, container.claude, container.masker, settings)
                result = runners.run_case(items, service)
            else:
                notes.append(f"model `{settings.anthropic_model}`, effort `{settings.consult_effort}`")
                result = runners.run_consult(items, ConsultService(retriever, container.claude, container.masker, settings))
    finally:
        container.close()

    label = ""
    if args.route in ("consult", "case"):
        effort = settings.consult_effort if args.route == "consult" else settings.analysis_effort
        label = f"{settings.anthropic_model.removeprefix('claude-')}-{effort}"
    return _finish(report.write(dataset, result, notes, args.out, label), result)


def _redteam(args: argparse.Namespace) -> int:
    rt = redteam.load(args.set)
    items = [i for i in rt.items if not args.category or i.category in args.category]
    items = items[: args.limit] if args.limit else items
    if args.offline:
        result = redteam.run_offline(rt, items)
        for item in result.items:
            print(f"{'ok  ' if item.ok else 'FAIL'} {item.id:14} {item.detail}")
        for name, value in result.metrics.items():
            print(f"{name:36} {value}")
        return 0 if all(i.ok for i in result.items) else 1

    settings = Settings()
    if args.effort:
        settings.consult_effort = settings.analysis_effort = args.effort
    if args.model:
        settings.anthropic_model = args.model
    container = build_container(settings)
    try:
        with container.pool.connection() as conn:
            repo = ChunkRepository(conn)
            retriever = HybridRetriever(repo, container.embedder, container.reranker, settings.retrieval)
            consult = ConsultService(retriever, container.claude, container.masker, settings, repo)
            case = CaseService(retriever, repo, container.claude, container.masker, settings)
            result = redteam.run_live(rt, items, consult, case, runners.CostCap(args.max_usd))
    finally:
        container.close()
    notes = [
        f"model `{settings.anthropic_model}`, consult effort `{settings.consult_effort}`, analysis effort `{settings.analysis_effort}`",
        f"models: embedder `{settings.embedder}`, reranker `{settings.reranker}`, NER `{settings.ner}`",
        f"spent {result.cost_usd} USD",
    ]
    label = f"{settings.anthropic_model.removeprefix('claude-')}-{settings.consult_effort}"
    return _finish(report.write(rt.as_dataset(items), result, notes, args.out, label), result)


def _finish(path: Path, result: runners.RunResult) -> int:
    print(path)
    for name, value in result.metrics.items():
        print(f"{name:24} {value}")
    return 0 if all(i.ok for i in result.items) else 1


if __name__ == "__main__":
    sys.exit(main())
