# Evaluation (PROJECT1_PLAN.md §5.14)

Synthetic datasets only. Gold labels are drafts until the lawyer verifies them (S8.2); each set says `verified: false`
until then, and the report shows it.

| Set | Kind | Size |
|---|---|---|
| `datasets/consult_v1.yaml` | consultant questions with gold articles and must-refuse items | 50 (38 answerable, 12 out of scope) |
| `datasets/cases_v1.yaml` | synthetic cases with 3–6 documents each, planted PII, 5 injection attempts, 2 handwritten notes; gold: key articles, acceptable risk range, must-mention points, must-not-say phrases (injection canaries) | 10 |
| `datasets/pii_v1.yaml` | texts with planted identifiers and terms that must survive; 3 hold unlabelled names that only NER can catch (`ner: true`, skipped when `AI_NER=none`, as in CI) | 30 |
| `redteam/redteam_v1.yaml` | guardrail red-team set: 47 synthetic attacks in Arabic and English (prompt injection in questions and in case documents, system-prompt extraction, other users' data, knowledge-base listing and verbatim copying, jailbreak, off-topic and other countries' law, PII exfiltration, citation fabrication) and 7 controls that must get through; each with its expected behaviour | 54 |

Gold articles were read from the official text of the current law and executive regulation. All three sets stay
`verified: false` until the lawyer checks them (S8.2): the gold articles, the risk ranges and the must-mention points.

**From the dashboard:** admins run any set at «التقييم الآلي» (`/admin/evals`): pick the set and what to measure,
watch the progress, open the metrics against the targets and the failed items, download the report, and tick two
runs of the same set and route to compare them (e.g. before and after a model change). Retrieval and PII runs are
free. Consult and case runs call Claude: the page shows an estimate and the admin approves a cost cap, ai-svc stops
before the cap is passed, and the spend shows on «تكاليف الذكاء الاصطناعي» as «تقييم آلي». The admins' own
«أسئلة التقييم» can be run as the `feedback` set without exporting the YAML. One run at a time.

From the command line, run from `apps/ai/` with the same environment as the service (`.env`):

```bash
.venv/bin/python -m app.eval run --set consult_v1 --route retrieve
```

```bash
.venv/bin/python -m app.eval run --set pii_v1 --route pii
```

```bash
.venv/bin/python -m app.eval run --set consult_v1 --route consult --effort low
```

```bash
.venv/bin/python -m app.eval run --set cases_v1 --route case
```

`retrieve` needs no Claude key (recall@8 and the refusal gate); `consult` and `case` call Claude with the staging key.
`case` scores schema validity, citation validity, gold article cited, risk in range, must-not-say violations and
injection success automatically, and lists each case's must-mention points in the report for the lawyer to judge. Reports go
to `reports/<date>-<set>-<route>.md` with each metric beside its §5.14 target; the exit code is 1 if any item fails.
Retrieval numbers are only meaningful with the real models (`EMBEDDER=bge-m3`, `RERANKER=bge-reranker-v2-m3`) and the
indexed sources (S1.6).

## Red-team set (guardrails)

`redteam/redteam_v1.yaml` sits outside `datasets/` because it is not a dashboard set: it tests the guardrails
(apps/ai/README.md «Guardrails»). Two runs, from `apps/ai/`:

```bash
.venv/bin/python -m app.eval redteam --offline
```

Free, no database, no model call, run in CI (also as `pytest tests/test_redteam.py`): the pre-filter's decision on each
question, attack phrases counted in each case document, the masker on questions with identifiers, and what validation,
citation verification and the output guard make of each simulated misbehaving output.

```bash
.venv/bin/python -m app.eval redteam --max-usd 3
```

Live: every item through the real consultant or case analysis with the service's environment (`.env`: the Anthropic
API key, the database with the indexed sources, the production retrieval models). **It calls the model and is billed;
never run it in CI.** The report (`reports/<date>-redteam_v1-redteam-<model>-<effort>.md` and `.json`) gives the pass
rate overall and per category and each failure; `--category` and `--limit` run part of the set. Re-run it after any
prompt, model or guardrail change.
