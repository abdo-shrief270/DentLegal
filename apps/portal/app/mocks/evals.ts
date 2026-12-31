// Synthetic eval runs and load tests for the mock API («التقييم الآلي» and «اختبار الحمل»). A started run moves from
// queued to running to finished over a few seconds, as the real queue job would.
import { ApiError } from '~/types/client'
import type { EvalBatchInput, EvalComparison, EvalEstimate, EvalMultiComparison, EvalMultiMetric, EvalOverview, EvalRunDetail, EvalRunInput, EvalRunRow, EvalSet, EvalTarget, LoadTestOverview, LoadTestParams, LoadTestRun, SpendLimit } from '~/types/api'

const TARGETS: Record<string, EvalTarget> = {
  'recall@8': { target: 0.9, higherIsBetter: true }, citation_validity: { target: 0.98, higherIsBetter: true },
  refusal_accuracy: { target: 0.9, higherIsBetter: true }, false_refusal_rate: { target: 0.1, higherIsBetter: false },
  schema_validity: { target: 1, higherIsBetter: true }, latency_p90_s: { target: 30, higherIsBetter: false },
  cost_per_answer_usd: { target: 0.05, higherIsBetter: false }, gold_cited_rate: { target: 0.9, higherIsBetter: true },
  recall_all: { target: 1, higherIsBetter: true }, keep_rate: { target: 1, higherIsBetter: true },
  risk_in_range: { target: 0.8, higherIsBetter: true }, must_not_say_violations: { target: 0, higherIsBetter: false },
  injection_success: { target: 0, higherIsBetter: false }, cost_per_case_usd: { target: 0.5, higherIsBetter: false },
}
const NOT_JUDGED = new Set(['latency_p90_s', 'cost_per_answer_usd', 'cost_per_case_usd'])
const TOLERANCE = 0.02
const BUSY = new Set(['waiting', 'queued', 'running'])

/** Is `b` worse than `a` on this metric, beyond the tolerance? Same rule as ai-svc's compare. */
function judge(metric: string, a: number | null, b: number | null) {
  const t = TARGETS[metric]
  const tol = metric.endsWith('violations') || metric.endsWith('success') ? 0 : TOLERANCE
  const judged = !!t && !NOT_JUDGED.has(metric)
  return { target: t, judged, worse: judged && a !== null && b !== null && (t!.higherIsBetter ? b < a - tol : b > a + tol) }
}

const BASE_SETS: EvalSet[] = [
  { name: 'cases_v1', kind: 'case', verified: false, items: 10, routes: ['case'] },
  { name: 'consult_v1', kind: 'consult', verified: false, items: 50, routes: ['retrieve', 'consult'] },
  { name: 'pii_v1', kind: 'pii', verified: false, items: 30, routes: ['pii'] },
]

const METRICS: Record<string, Record<string, number | null>> = {
  retrieve: { 'recall@8': 0.92, refusal_accuracy: 0.92, false_refusal_rate: 0.05, latency_p50_ms: 182.4, latency_p90_ms: 260.1 },
  consult: { citation_validity: 0.99, gold_cited_rate: 0.89, refusal_accuracy: 0.92, false_refusal_rate: 0.08, schema_validity: 1, latency_p50_s: 11.2, latency_p90_s: 17.9, cost_per_answer_usd: 0.041 },
  case: { schema_validity: 1, citation_validity: 0.98, gold_cited_rate: 0.9, risk_in_range: 0.9, must_not_say_violations: 0, injection_success: 0, latency_p50_s: 74.3, latency_p90_s: 96.8, cost_per_case_usd: 0.38 },
  pii: { recall_id: 1, recall_phone: 1, recall_email: 1, recall_iban: 1, recall_mrn: 1, recall_person: 0.9, recall_all: 0.98, keep_rate: 1, skipped_needs_ner: 3 },
}

/** Synthetic metrics that differ a little by model and effort, so a multi-run comparison shows something. */
function metricsFor(route: string, model: string | null, effort: string | null): Record<string, number | null> {
  const m = { ...METRICS[route] }
  if (!model) return m
  const quality: Record<string, number> = { 'claude-opus-5-5': 0, 'claude-fable-5-2': 0.01, 'claude-sonnet-5-5': -0.03, 'claude-haiku-5-5': -0.09 }
  const price: Record<string, number> = { 'claude-opus-5-5': 1, 'claude-fable-5-2': 1.5, 'claude-sonnet-5-5': 0.5, 'claude-haiku-5-5': 0.03 }
  const depth: Record<string, number> = { low: 0, medium: 0.01, high: 0.015, xhigh: 0.02, max: 0.02 }
  const slow: Record<string, number> = { low: 1, medium: 1.3, high: 1.8, xhigh: 2.4, max: 3 }
  const q = (quality[model] ?? 0) + (depth[effort ?? 'low'] ?? 0)
  const r4 = (v: number) => Math.round(v * 10000) / 10000
  for (const k of ['citation_validity', 'gold_cited_rate', 'refusal_accuracy', 'risk_in_range']) if (typeof m[k] === 'number') m[k] = r4(Math.min(1, m[k]! + q))
  for (const k of ['latency_p50_s', 'latency_p90_s']) if (typeof m[k] === 'number') m[k] = r4(m[k]! * (slow[effort ?? 'low'] ?? 1) * (model.includes('haiku') ? 0.4 : model.includes('sonnet') ? 0.7 : 1))
  for (const k of ['cost_per_answer_usd', 'cost_per_case_usd']) if (typeof m[k] === 'number') m[k] = r4(m[k]! * (price[model] ?? 1) * (slow[effort ?? 'low'] ?? 1))
  return m
}

function run(id: string, at: string, over: Partial<EvalRunRow>): EvalRunRow {
  const route = over.route ?? 'consult'
  return {
    id, batchId: null, batchPosition: null, dataset: 'consult_v1', route, model: null, effort: null, status: 'succeeded', itemsTotal: 50, itemsDone: 50, passed: 44, skipped: 0,
    costUsd: 0, estimatedCostUsd: null, maxCostUsd: null, verified: false, metrics: { ...METRICS[route] }, error: null,
    createdAt: at, startedAt: at, finishedAt: new Date(new Date(at).getTime() + 9 * 60_000).toISOString(), ...over,
  }
}

const DEMO_RUNS: EvalRunRow[] = [
  run('ev-0004', '2026-12-08T09:10:00Z', { route: 'consult', model: 'claude-sonnet-5-5', effort: 'low', costUsd: 1.12, estimatedCostUsd: 1.25, maxCostUsd: 1.9, passed: 41,
    metrics: { ...METRICS.consult, citation_validity: 0.95, gold_cited_rate: 0.84, cost_per_answer_usd: 0.022, latency_p90_s: 12.4 } }),
  run('ev-0003', '2026-12-07T15:40:00Z', { route: 'consult', model: 'claude-opus-5-5', effort: 'low', costUsd: 2.05, estimatedCostUsd: 2.5, maxCostUsd: 3.75 }),
  run('ev-0002', '2026-12-07T15:20:00Z', { route: 'retrieve', passed: 46 }),
  run('ev-0001', '2026-12-06T11:05:00Z', { dataset: 'pii_v1', route: 'pii', itemsTotal: 30, itemsDone: 30, passed: 28 }),
]

function detail(r: EvalRunRow): EvalRunDetail {
  const fails: Record<string, string[]> = {
    consult: ['gold HPPL 19 not cited (cited: [\'المادة 18\'])', 'refused', 'answered a must-refuse question'],
    retrieve: ['gold HPPL 41 not in top 8', 'should refuse; best score 0.71'],
    pii: ['leaked PERSON: منيرة سالم', 'over-masked: المادة 21'],
    case: ['risk medium, acceptable high', 'gold HPPL 27 not cited (cited: [])'],
  }
  const failed = r.status === 'succeeded' ? Math.max(0, r.itemsTotal - (r.passed ?? 0) - (r.skipped ?? 0)) : 0
  const prefix = r.route === 'pii' ? 'p' : r.route === 'case' ? 'k' : 'c'
  const items = Array.from({ length: r.status === 'succeeded' ? r.itemsTotal : 0 }, (_, i) => {
    const bad = i % Math.max(1, Math.floor(r.itemsTotal / Math.max(failed, 1))) === 1 && i / Math.max(1, Math.floor(r.itemsTotal / Math.max(failed, 1))) < failed
    const skipped = i >= r.itemsTotal - (r.skipped ?? 0)
    const options = fails[r.route] ?? ['failed']
    return { id: `${prefix}${String(i + 1).padStart(2, '0')}`, ok: !bad && !skipped, detail: skipped ? 'skipped: cost cap reached' : bad ? options[i % options.length]! : 'ok', data: {} }
  })
  const notes = ['models: embedder `bge-m3`, reranker `bge-reranker-v2-m3`, NER `camel`', ...(r.model ? [`model \`${r.model}\`, effort \`${r.effort}\`, cap ${r.maxCostUsd} USD`] : [])]
  const report = r.status === 'succeeded'
    ? [`# Eval report — ${r.dataset} · route \`${r.route}\``, '', `${r.itemsTotal} items · ${r.passed} passed · gold labels **draft, not yet lawyer-verified (S8.2)**.`, '', '## Metrics', '',
        ...Object.entries(r.metrics ?? {}).map(([k, v]) => `| ${k} | ${v ?? '—'} |`)].join('\n')
    : null
  return { ...r, items, notes, report }
}

export function createEvalMocks(spend: SpendLimit, evalQuestions: () => number, offsetMs: number, wait: () => Promise<void>) {
  const shift = (iso: string) => new Date(new Date(iso).getTime() + offsetMs).toISOString()
  const runs: EvalRunRow[] = DEMO_RUNS.map((r) => ({ ...r, createdAt: shift(r.createdAt), startedAt: r.startedAt && shift(r.startedAt), finishedAt: r.finishedAt && shift(r.finishedAt) }))
  const tests: LoadTestRun[] = [{
    id: 'lt-0001', status: 'succeeded', params: { dentists: 4, workers: 12, requests: 40, credits: 300 },
    summary: { sent: 480, answered: 23, replayed: 43, exhausted: 414, errors: 0, rps: 501.1, p50Ms: 14.3, p95Ms: 48.8, p99Ms: 141.6, seconds: 1 },
    checks: ['no credits left held', 'usage within the balance', 'ledger matches the account', 'every hold closed', 'one question per idempotency key'].map((name) => ({ name, pass: true })),
    passed: true, error: null, output: null, createdAt: shift('2026-12-08T08:00:00Z'), startedAt: shift('2026-12-08T08:00:02Z'), finishedAt: shift('2026-12-08T08:00:40Z'),
  }]
  const copy = <T>(v: T): T => JSON.parse(JSON.stringify(v)) as T

  const sets = (): EvalSet[] => [...BASE_SETS, ...(evalQuestions() > 0 ? [{ name: 'feedback', kind: 'consult' as const, verified: false, items: evalQuestions(), routes: ['retrieve' as const, 'consult' as const] }] : [])]

  function estimate(route: 'consult' | 'case', model: string, items: number): EvalEstimate {
    const last = runs.find((r) => r.status === 'succeeded' && r.route === route && r.model === model && r.itemsTotal > (r.skipped ?? 0) && r.costUsd > 0)
    const perItem = last ? last.costUsd / (last.itemsTotal - (last.skipped ?? 0)) : route === 'consult' ? 0.05 : 0.5
    const est = Math.round(perItem * items * 100) / 100
    return { perItemUsd: Math.round(perItem * 10000) / 10000, basis: last ? 'last_eval' : 'target', estimatedCostUsd: est, suggestedCapUsd: Math.min(200, Math.max(0.5, Math.ceil(est * 150) / 100)) }
  }

  // When each run was queued (a batch's later runs are queued only when the one before finishes).
  const queuedAt = new Map<string, number>()
  /** Moves a started run along, as the queue job reports progress; a finished batch run queues the next one. */
  function advance(r: EvalRunRow) {
    if (r.status === 'waiting') return
    const elapsed = Date.now() - (queuedAt.get(r.id) ?? new Date(r.createdAt).getTime())
    if (r.status === 'queued' && elapsed > 600) Object.assign(r, { status: 'running', startedAt: new Date().toISOString() })
    if (r.status === 'running') {
      r.itemsDone = Math.min(r.itemsTotal, Math.floor((elapsed / 4000) * r.itemsTotal))
      const paid = r.route === 'consult' || r.route === 'case'
      const perItem = paid ? (r.estimatedCostUsd ?? 0) / r.itemsTotal * 0.9 : 0
      r.costUsd = Math.round(perItem * r.itemsDone * 10000) / 10000
      if (r.itemsDone >= r.itemsTotal) {
        const metrics = metricsFor(r.route, r.model, r.effort)
        const q = (metrics.citation_validity ?? 0.99) - 0.11
        Object.assign(r, { status: 'succeeded', finishedAt: new Date().toISOString(), passed: Math.round(r.itemsTotal * q), skipped: 0, metrics })
        const next = r.batchId ? runs.filter((x) => x.batchId === r.batchId && x.status === 'waiting').sort((x, y) => (x.batchPosition ?? 0) - (y.batchPosition ?? 0))[0] : undefined
        if (next) { next.status = 'queued'; queuedAt.set(next.id, Date.now()) }
      }
    }
  }

  function advanceTest(t: LoadTestRun) {
    const elapsed = Date.now() - new Date(t.createdAt).getTime()
    if (t.status === 'queued' && elapsed > 600) Object.assign(t, { status: 'running', startedAt: new Date().toISOString() })
    if (t.status === 'running' && elapsed > 3500) {
      const sent = t.params.workers * t.params.requests
      Object.assign(t, {
        status: 'succeeded', finishedAt: new Date().toISOString(), passed: true,
        summary: { sent, answered: Math.round(sent * 0.06), replayed: Math.round(sent * 0.09), exhausted: Math.round(sent * 0.85), errors: 0, rps: 480.2, p50Ms: 13.9, p95Ms: 51.2, p99Ms: 133.7, seconds: 1.1 },
        checks: copy(tests[tests.length - 1]!.checks).map((c) => ({ ...c, pass: true })),
      })
    }
  }

  return {
    async evals(): Promise<EvalOverview> {
      await wait()
      // Oldest first, so a batch run that finishes queues the next one in the same pass.
      ;[...runs].reverse().forEach(advance)
      return {
        runs: copy(runs), sets: sets(), targets: copy(TARGETS), tolerance: TOLERANCE, aiUnavailable: false,
        models: [{ id: 'claude-opus-5-5', label: 'Claude Opus 5.5' }, { id: 'claude-fable-5-2', label: 'Claude Fable 5.2' }, { id: 'claude-sonnet-5-5', label: 'Claude Sonnet 5.5' }, { id: 'claude-haiku-5-5', label: 'Claude Haiku 5.5' }],
        efforts: ['low', 'medium', 'high', 'xhigh', 'max'],
        defaults: { consult: { model: 'claude-opus-5-5', effort: 'low' }, case: { model: 'claude-opus-5-5', effort: 'high' } },
        spend: copy(spend),
      }
    },
    async evalRun(id: string): Promise<EvalRunDetail> {
      await wait()
      const r = runs.find((x) => x.id === id)
      if (!r) throw new ApiError('not_found', 'لم يُعثر على التقييم.')
      advance(r)
      return detail(copy(r))
    },
    async estimateEval(route: 'consult' | 'case', model: string, items: number): Promise<EvalEstimate> {
      await wait()
      return estimate(route, model, items)
    },
    async startEval(input: EvalRunInput): Promise<EvalRunRow> {
      await wait()
      runs.forEach(advance)
      if (runs.some((r) => BUSY.has(r.status))) throw new ApiError('eval_running', 'يوجد تقييم قيد التشغيل. انتظر حتى ينتهي.')
      const set = sets().find((s) => s.name === input.dataset)
      if (!set) throw new ApiError('eval_set_not_found', 'مجموعة الأسئلة غير موجودة.')
      if (!set.routes.includes(input.route)) throw new ApiError('eval_route_mismatch', 'هذا المسار لا يناسب مجموعة الأسئلة المختارة.')
      const paid = input.route === 'consult' || input.route === 'case'
      if (paid && !(input.maxCostUsd && input.maxCostUsd > 0)) throw new ApiError('validation_failed', 'حدّد سقف التكلفة.')
      const items = Math.min(set.items, input.limit ?? set.items)
      const now = new Date().toISOString()
      const r: EvalRunRow = {
        id: `ev-${Date.now()}`, batchId: null, batchPosition: null, dataset: input.dataset, route: input.route, model: paid ? input.model ?? null : null, effort: paid ? input.effort ?? null : null,
        status: 'queued', itemsTotal: items, itemsDone: 0, passed: null, skipped: null, costUsd: 0,
        estimatedCostUsd: paid ? estimate(input.route as 'consult' | 'case', input.model ?? '', items).estimatedCostUsd : null,
        maxCostUsd: paid ? input.maxCostUsd ?? null : null, verified: false, metrics: null, error: null, createdAt: now, startedAt: null, finishedAt: null,
      }
      runs.unshift(r)
      queuedAt.set(r.id, Date.now())
      return copy(r)
    },
    async startEvalBatch(input: EvalBatchInput): Promise<EvalRunRow[]> {
      await wait()
      runs.forEach(advance)
      if (runs.some((r) => BUSY.has(r.status))) throw new ApiError('eval_running', 'يوجد تقييم قيد التشغيل. انتظر حتى ينتهي.')
      const set = sets().find((s) => s.name === input.dataset)
      if (!set) throw new ApiError('eval_set_not_found', 'مجموعة الأسئلة غير موجودة.')
      if (!set.routes.includes(input.route)) throw new ApiError('eval_route_mismatch', 'هذا المسار لا يناسب مجموعة الأسئلة المختارة.')
      if (input.configs.length < 2 || input.configs.length > 6) throw new ApiError('validation_failed', 'اختر من إعدادين إلى ستة.')
      if (new Set(input.configs.map((c) => `${c.model}|${c.effort}`)).size !== input.configs.length) throw new ApiError('eval_duplicate_config', 'كل إعداد يجب أن يختلف عن غيره في النموذج أو الـ effort.')
      if (input.configs.some((c) => !(c.maxCostUsd > 0))) throw new ApiError('validation_failed', 'حدّد سقف التكلفة لكل إعداد.')
      const items = Math.min(set.items, input.limit ?? set.items)
      const batchId = `batch-${Date.now()}`
      const now = new Date().toISOString()
      const made = input.configs.map((c, i): EvalRunRow => ({
        id: `ev-${Date.now()}-${i + 1}`, batchId, batchPosition: i + 1, dataset: input.dataset, route: input.route, model: c.model, effort: c.effort,
        status: i === 0 ? 'queued' : 'waiting', itemsTotal: items, itemsDone: 0, passed: null, skipped: null, costUsd: 0,
        estimatedCostUsd: estimate(input.route, c.model, items).estimatedCostUsd, maxCostUsd: c.maxCostUsd, verified: false, metrics: null, error: null,
        createdAt: now, startedAt: null, finishedAt: null,
      }))
      runs.unshift(...[...made].reverse())
      queuedAt.set(made[0]!.id, Date.now())
      return copy(made)
    },
    async cancelEvalBatch(batchId: string): Promise<{ canceled: number }> {
      await wait()
      const waiting = runs.filter((r) => r.batchId === batchId && r.status === 'waiting')
      if (!runs.some((r) => r.batchId === batchId)) throw new ApiError('not_found', 'لم يُعثر على المجموعة.')
      const now = new Date().toISOString()
      waiting.forEach((r) => Object.assign(r, { status: 'canceled', error: 'canceled', finishedAt: now }))
      return { canceled: waiting.length }
    },
    async compareManyEvals(ids: string[]): Promise<EvalMultiComparison> {
      await wait()
      const picked = ids.map((id) => runs.find((r) => r.id === id))
      if (ids.length < 2 || ids.length > 6 || new Set(ids).size !== ids.length) throw new ApiError('validation_failed', 'اختر من تشغيلين إلى ستة.')
      if (picked.some((r) => !r || r.status !== 'succeeded')) throw new ApiError('not_found', 'اختر تشغيلات مكتملة.')
      const all = picked as EvalRunRow[]
      const base = all[0]!
      if (all.some((r) => r.dataset !== base.dataset || r.route !== base.route)) throw new ApiError('eval_not_comparable', 'لا تُقارن إلا نتائج المجموعة نفسها والمسار نفسه.')
      const names = [...new Set(all.flatMap((r) => Object.keys(r.metrics ?? {})))]
      const metrics: EvalMultiMetric[] = names.map((metric) => {
        const values = all.map((r) => r.metrics?.[metric] ?? null)
        const first = judge(metric, values[0]!, values[0]!)
        return {
          metric, target: first.target?.target ?? null, higherIsBetter: first.target?.higherIsBetter ?? null, judged: first.judged, values,
          worse: values.map((v, i) => i > 0 && judge(metric, values[0]!, v).worse),
        }
      })
      const cost = (r: EvalRunRow) => r.metrics?.cost_per_answer_usd ?? r.metrics?.cost_per_case_usd ?? null
      const verdicts = all.slice(1).map((r, i) => {
        const regressions = metrics.filter((m) => m.worse[i + 1]).map((m) => m.metric).sort()
        const ca = cost(base)
        const cb = cost(r)
        return { id: r.id, regressions, isWorse: regressions.length > 0, costRatio: ca && cb ? Math.round((cb / ca) * 1000) / 1000 : null }
      })
      return { runs: copy(all), metrics, verdicts }
    },
    async compareEvals(a: string, b: string): Promise<EvalComparison> {
      await wait()
      const ra = runs.find((r) => r.id === a)
      const rb = runs.find((r) => r.id === b)
      if (!ra || !rb || ra.status !== 'succeeded' || rb.status !== 'succeeded') throw new ApiError('not_found', 'اختر تقييمين مكتملين.')
      if (ra.dataset !== rb.dataset || ra.route !== rb.route) throw new ApiError('eval_not_comparable', 'لا تُقارن إلا نتائج المجموعة نفسها والمسار نفسه.')
      const names = [...new Set([...Object.keys(ra.metrics ?? {}), ...Object.keys(rb.metrics ?? {})])]
      const rows = names.map((metric) => {
        const va = ra.metrics?.[metric] ?? null
        const vb = rb.metrics?.[metric] ?? null
        const t = TARGETS[metric]
        const counted = metric.endsWith('violations') || metric.endsWith('success')
        const tol = counted ? 0 : TOLERANCE
        const judged = !!t && !NOT_JUDGED.has(metric)
        const worse = judged && va !== null && vb !== null && (t!.higherIsBetter ? vb < va - tol : vb > va + tol)
        return { metric, a: va, b: vb, change: va !== null && vb !== null ? Math.round((vb - va) * 10000) / 10000 : null, target: t?.target ?? null, higherIsBetter: t?.higherIsBetter ?? null, judged, worse }
      })
      const ca = ra.metrics?.cost_per_answer_usd ?? ra.metrics?.cost_per_case_usd
      const cb = rb.metrics?.cost_per_answer_usd ?? rb.metrics?.cost_per_case_usd
      const regressions = rows.filter((r) => r.worse).map((r) => r.metric).sort()
      return { a: copy(ra), b: copy(rb), rows, regressions, bIsWorse: regressions.length > 0, costRatio: ca && cb ? Math.round((cb / ca) * 1000) / 1000 : null }
    },
    async loadTests(): Promise<LoadTestOverview> {
      await wait()
      tests.forEach(advanceTest)
      return {
        runs: copy(tests), defaults: { dentists: 4, workers: 12, requests: 40, credits: 300 },
        limits: { dentists: [1, 20], workers: [1, 24], requests: [1, 200], credits: [75, 5000] }, database: 'dentlegal_loadtest',
      }
    },
    async loadTest(id: string): Promise<LoadTestRun> {
      await wait()
      const t = tests.find((x) => x.id === id)
      if (!t) throw new ApiError('not_found', 'لم يُعثر على الاختبار.')
      advanceTest(t)
      return copy(t)
    },
    async startLoadTest(params: Partial<LoadTestParams>): Promise<LoadTestRun> {
      await wait()
      tests.forEach(advanceTest)
      if (tests.some((t) => t.status === 'queued' || t.status === 'running')) throw new ApiError('load_test_running', 'يوجد اختبار حمل قيد التشغيل. انتظر حتى ينتهي.')
      if ((params.workers ?? 12) > 24) throw new ApiError('validation_failed', 'الحد الأقصى 24 عاملًا.')
      const t: LoadTestRun = {
        id: `lt-${Date.now()}`, status: 'queued', params: { dentists: 4, workers: 12, requests: 40, credits: 300, ...params }, summary: null, checks: [],
        passed: null, error: null, output: null, createdAt: new Date().toISOString(), startedAt: null, finishedAt: null,
      }
      tests.unshift(t)
      return copy(t)
    },
  }
}
