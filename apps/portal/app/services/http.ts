// Laravel API client (PROJECT1_PLAN.md §4.2). Sanctum SPA cookie mode: the session lives in an httpOnly
// cookie; $fetch sends it with `credentials: 'include'` and Laravel's XSRF token header.
// Every call matches the Laravel routes (apps/api/routes/web.php, apps/api/routes/api.php).
import type { AdminPermission, AdminRole, AddonPack, AiCosts, EvalCandidate, EvalCompareRow, EvalComparison, EvalEstimate, EvalMultiComparison, EvalMultiMetric, EvalItemResult, EvalOverview, EvalRunDetail, EvalRunRow, LoadTestOverview, LoadTestRun, ReviewTimes, SpendLimit, AiRunRow, AiSettings, AiUseSetting, AiRunSummary, CitationRef, CreditLine, CreditSummary, DentistDetail, InviteDelivery, CitationSample, DentistRow, FeedbackRow, InternalNote, KnowledgeChunk, KnowledgeSource, LawyerRow, RatingRow, ReviewDetail, ReviewListItem, Role, SessionUser, SourceVersion, StatsOverview } from '~/types/api'
import type { DashboardApi, TwoFactorSetup } from '~/types/client'
import { ApiError } from '~/types/client'
import { createDcHttpApi } from './dc'
import { createDcOversightHttpApi } from './dcOversight'
import { createNdaHttpApi } from './nda'
import { createTeamHttpApi } from './team'
import { createSecurityHttpApi } from './security'

function xsrfToken(): string | undefined {
  const match = document.cookie.match(/(?:^|; )XSRF-TOKEN=([^;]+)/)
  return match ? decodeURIComponent(match[1]!) : undefined
}

export function createHttpApi(baseURL: string): DashboardApi {
  const request = async <T>(path: string, options: { method?: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE'; body?: unknown; query?: Record<string, string>; responseType?: 'json' | 'text' } = {}): Promise<T> => {
    try {
      const token = xsrfToken()
      return await $fetch<T>(path, {
        baseURL, credentials: 'include', method: options.method ?? 'GET', body: options.body as Record<string, unknown> | FormData | undefined, query: options.query,
        ...(options.responseType === 'text' ? { responseType: 'text' as const } : {}),
        headers: { Accept: 'application/json', ...(token ? { 'X-XSRF-TOKEN': token } : {}) },
      })
    } catch (error: unknown) {
      const data = (error as { data?: { error?: { code?: string; message?: string; details?: Record<string, unknown> } } }).data
      throw new ApiError(data?.error?.code ?? 'network_error', data?.error?.message ?? 'تعذّر الاتصال بالخادم. حاول مرة أخرى.', data?.error?.details ?? {})
    }
  }
  const unwrap = async <T>(promise: Promise<{ data: T }>) => (await promise).data

  // Shapes returned by the Laravel dashboard auth routes (apps/api/routes/web.php).
  interface ApiSessionUser {
    id: string; name: string | null; email: string; role: Role; two_factor: { enabled: boolean; passed: boolean }
    admin_role?: AdminRole | null; admin_role_label?: string | null; permissions?: AdminPermission[]
  }
  interface ApiTwoFactorSetup { secret: string; otpauth_uri: string; recovery_codes: string[] }
  const toSessionUser = (u: ApiSessionUser): SessionUser => {
    const name = u.name ?? u.email
    const initials = name.replace(/^(أ|م|د)\.\s*/, '').split(/\s+/).map((w) => w.replace(/^ال/, '')[0] ?? '').join('').slice(0, 2)
    const subtitle = u.role === 'admin' ? (u.admin_role_label ?? 'إدارة المنصة') : 'محامٍ مراجِع'
    return { id: u.id, name, email: u.email, role: u.role, initials, subtitle, adminRole: u.admin_role ?? null, permissions: u.permissions ?? [] }
  }
  // Lawyer and admin payloads are snake_case (Laravel); the dashboard types are camelCase.
  const camel = (v: unknown): unknown => Array.isArray(v) ? v.map(camel)
    : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k.replace(/_([a-z])/g, (_, c: string) => c.toUpperCase()), camel(x)]))
      : v
  // Invite responses carry the row plus the one-time code or link; keep the two apart.
  const split = <T>(data: unknown): { row: T; delivery: InviteDelivery } => {
    const { inviteCode, inviteMessage, inviteUrl, ...row } = camel(data) as Record<string, unknown>
    return { row: row as T, delivery: { inviteCode, inviteMessage, inviteUrl } as InviteDelivery }
  }
  const toSample = (row: unknown): CitationSample => { const c = camel(row) as CitationSample; return { ...c, note: c.note ?? '' } }
  const snake = (v: unknown): unknown => Array.isArray(v) ? v.map(snake)
    : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k.replace(/[A-Z]/g, (c) => `_${c.toLowerCase()}`), snake(x)]))
      : v
  // A citation's check result sits under `verification` in the API; the editor reads `reason` on the citation.
  const withReasons = (detail: ReviewDetail): ReviewDetail => {
    for (const version of detail.versions) {
      for (const p of [version.content.intro, ...version.content.sections.flatMap((s) => s.paragraphs)]) {
        for (const c of p.citations as (CitationRef & { verification?: { reason?: CitationRef['reason'] | null } })[]) c.reason = c.verification?.reason ?? undefined
      }
    }
    return detail
  }
  const review = async (promise: Promise<{ data: unknown }>) => withReasons(camel(await unwrap(promise)) as ReviewDetail)
  const toSetup = (s: ApiTwoFactorSetup): TwoFactorSetup => ({
    secret: s.secret.replace(/(.{4})/g, '$1 ').trim(), otpauthUrl: s.otpauth_uri, recoveryCodes: s.recovery_codes,
  })

  return {
    auth: {
      async login(email, password) {
        await request('/sanctum/csrf-cookie')
        const res = await unwrap(request<{ data: { two_factor_required: boolean; enrolment_required: boolean } }>('/login', { method: 'POST', body: { email, password } }))
        return { twoFactorRequired: res.two_factor_required }
      },
      twoFactorChallenge: async (input) => toSessionUser(await unwrap(request<{ data: ApiSessionUser }>('/two-factor-challenge', { method: 'POST', body: { code: input.code, recovery_code: input.recoveryCode } }))),
      async currentUser() {
        try {
          return toSessionUser(await unwrap(request<{ data: ApiSessionUser }>('/user')))
        } catch (e) {
          if (e instanceof ApiError && e.code === 'unauthenticated') return null
          throw e
        }
      },
      logout: () => request('/logout', { method: 'POST' }),
      getInvite: (token) => unwrap(request(`/invitations/${token}`)),
      async acceptInvite(token, password) {
        await request('/sanctum/csrf-cookie')
        return toSetup(await unwrap(request<{ data: ApiTwoFactorSetup }>(`/invitations/${token}/accept`, { method: 'POST', body: { password } })))
      },
      confirmTwoFactor: async (code) => toSessionUser(await unwrap(request<{ data: ApiSessionUser }>('/user/confirmed-two-factor-authentication', { method: 'POST', body: { code } }))),
    },
    lawyer: {
      listReviews: async (tab) => camel(await unwrap(request<{ data: unknown }>('/api/v1/lawyer/reviews', { query: { tab } }))) as ReviewListItem[],
      counts: () => unwrap(request('/api/v1/lawyer/reviews/counts')),
      claim: async (id) => { await request(`/api/v1/lawyer/reviews/${id}/claim`, { method: 'POST' }) },
      getReview: (id) => review(request(`/api/v1/lawyer/reviews/${id}`)),
      saveVersion: (id, content, note) => review(request(`/api/v1/lawyer/reviews/${id}/versions`, { method: 'POST', body: { content: snake(content), note: note || null } })),
      addNote: async (id, text) => camel(await unwrap(request<{ data: unknown }>(`/api/v1/lawyer/reviews/${id}/notes`, { method: 'POST', body: { text } }))) as InternalNote,
      // The approve dialog has the lawyer tick «أؤكد…» with the quality checks in view, so warnings count as confirmed.
      approve: (id) => review(request(`/api/v1/lawyer/reviews/${id}/approve`, { method: 'POST', body: { confirm_warnings: true } })),
      documentViewUrl: async (id) => camel(await unwrap(request<{ data: unknown }>(`/api/v1/lawyer/documents/${id}/view-url`))) as { url: string; expiresAt: string },
      // Rows are snake_case and `note` may be null; the sampling meta (accuracy so far) is not shown on this screen yet.
      listCitationSamples: async () => (await unwrap(request<{ data: unknown[] }>('/api/v1/lawyer/citation-samples'))).map(toSample),
      setVerdict: async (id, verdict, note) => toSample(await unwrap(request<{ data: unknown }>(`/api/v1/lawyer/citation-samples/${id}/verdict`, { method: 'POST', body: { verdict, note: note || null } }))),
    },
    admin: {
      async stats(range) {
        const s = camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/stats/overview', { query: { range } }))) as StatsOverview
        // Rates and times are null while there is no data yet; the cards show 0.
        const z = (n: number | null | undefined) => n ?? 0
        return {
          ...s, citationValidity: z(s.citationValidity),
          usefulRate: { overall: z(s.usefulRate.overall), consult: z(s.usefulRate.consult), analysis: z(s.usefulRate.analysis), draft: z(s.usefulRate.draft) },
          uploadToDraftMinutes: { p50: z(s.uploadToDraftMinutes.p50), p90: z(s.uploadToDraftMinutes.p90) },
        }
      },
      listDentists: async () => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/dentists'))) as DentistRow[],
      inviteDentist: async (input) => split<DentistRow>(await unwrap(request<{ data: unknown }>('/api/v1/admin/dentists', { method: 'POST', body: { ...input, email: input.email || null } }))),
      listLawyers: async () => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/lawyers'))) as LawyerRow[],
      inviteLawyer: async (input) => split<LawyerRow>(await unwrap(request<{ data: unknown }>('/api/v1/admin/lawyers', { method: 'POST', body: snake(input) }))),
      resendInvite: async (id) => split<object>(await unwrap(request<{ data: unknown }>(`/api/v1/admin/users/${id}/resend-invite`, { method: 'POST' }))).delivery,
      issueAccessCode: async (id) => split<object>(await unwrap(request<{ data: unknown }>(`/api/v1/admin/users/${id}/access-code`, { method: 'POST' }))).delivery,
      setActive: async (id, active) => { await request(`/api/v1/admin/users/${id}/${active ? 'activate' : 'deactivate'}`, { method: 'POST' }) },
      getDentist: async (id) => camel(await unwrap(request<{ data: unknown }>(`/api/v1/admin/dentists/${id}`))) as DentistDetail,
      updateDentist: async (id, patch) => camel(await unwrap(request<{ data: unknown }>(`/api/v1/admin/dentists/${id}`, { method: 'PATCH', body: snake(patch) }))) as DentistDetail,
      async setAllowance(id, credits, note) {
        const res = camel(await unwrap(request<{ data: unknown }>(`/api/v1/admin/dentists/${id}/credits/allowance`, { method: 'PUT', body: { credits, note: note || null } }))) as { transaction: CreditLine; credits: CreditSummary }
        return { line: res.transaction, credits: res.credits }
      },
      async grantAddon(id, input) {
        const body = { pack_id: input.packId ?? null, credits: input.credits ?? null, price_sar: input.priceSar ?? null, note: input.note || null }
        const res = camel(await unwrap(request<{ data: unknown }>(`/api/v1/admin/dentists/${id}/credits/addons`, { method: 'POST', body }))) as { transaction: CreditLine; credits: CreditSummary }
        return { line: res.transaction, credits: res.credits }
      },
      async creditHistory(id, filter) {
        const query: Record<string, string> = {}
        if (filter.type) query.type = filter.type
        if (filter.cursor) query.cursor = filter.cursor
        const res = await request<{ data: unknown[]; meta: { next_cursor: string | null } }>(`/api/v1/admin/dentists/${id}/credits/history`, { query })
        return { rows: camel(res.data) as CreditLine[], nextCursor: res.meta.next_cursor }
      },
      aiSettings: async () => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/ai-settings'))) as AiSettings,
      updateAiSetting: async (use, input) =>
        camel(await unwrap(request<{ data: unknown }>(`/api/v1/admin/ai-settings/${use}`, { method: 'PUT', body: snake(input) }))) as AiUseSetting,
      listAddonPacks: async () => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/addon-packs'))) as AddonPack[],
      createAddonPack: async (input) => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/addon-packs', { method: 'POST', body: snake(input) }))) as AddonPack,
      updateAddonPack: async (id, patch) => camel(await unwrap(request<{ data: unknown }>(`/api/v1/admin/addon-packs/${id}`, { method: 'PATCH', body: snake(patch) }))) as AddonPack,
      listSources: async () => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/knowledge/sources'))) as KnowledgeSource[],
      getVersion: async (id) => camel(await unwrap(request<{ data: unknown }>(`/api/v1/admin/knowledge/versions/${id}`))) as { source: KnowledgeSource; version: SourceVersion },
      listChunks: async (id) => camel(await unwrap(request<{ data: unknown }>(`/api/v1/admin/knowledge/versions/${id}/chunks`, { query: { per_page: '200' } }))) as KnowledgeChunk[],
      async uploadVersion(input) {
        if (!input.file) throw new ApiError('file_required', 'اختر الملف أولًا.')
        const form = new FormData()
        form.append('file', input.file)
        form.append('edition', input.edition)
        form.append('extraction_method', input.extractionMethod)
        if (input.effectiveFrom) form.append('effective_from', input.effectiveFrom)
        if (!input.sourceId) form.append('new_source_title', input.newSourceTitle)
        if (!input.sourceId && input.newSourceType) form.append('new_source_type', input.newSourceType)
        return camel(await unwrap(request<{ data: unknown }>(`/api/v1/admin/knowledge/sources/${input.sourceId ?? 'new'}/versions`, { method: 'POST', body: form }))) as SourceVersion
      },
      publishVersion: async (id) => { await request(`/api/v1/admin/knowledge/versions/${id}/publish`, { method: 'POST' }) },
      archiveVersion: async (id) => { await request(`/api/v1/admin/knowledge/versions/${id}/archive`, { method: 'POST' }) },
      reindexVersion: async (id) => { await request(`/api/v1/admin/knowledge/versions/${id}/reindex`, { method: 'POST' }) },
      deleteVersion: async (id) => { await request(`/api/v1/admin/knowledge/versions/${id}`, { method: 'DELETE' }) },
      listRatings: async () => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/ratings'))) as RatingRow[],
      listFeedback: async () => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/feedback'))) as FeedbackRow[],
      setFeedbackStatus: async (id, status) => { await request(`/api/v1/admin/feedback/${id}`, { method: 'PATCH', body: { status } }) },
      listAiRuns: async (f) => {
        const query: Record<string, string> = {}
        if (f.id) query.id = f.id
        if (f.runType) query.run_type = f.runType
        if (f.problems) query.problems = '1'
        if (f.from) query.from = f.from
        if (f.to) query.to = f.to
        const res = await request<{ data: unknown[]; meta: unknown }>('/api/v1/admin/ai-runs', { query })
        return { rows: camel(res.data) as AiRunRow[], summary: camel(res.meta) as AiRunSummary }
      },
      aiCosts: async (range) => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/ai-costs', { query: { range } }))) as AiCosts,
      spendLimit: async () => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/ai-spend-limit'))) as SpendLimit,
      setSpendLimit: async (usd) =>
        camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/ai-spend-limit', { method: 'PUT', body: { daily_limit_usd: usd } }))) as SpendLimit,
      reviewTimes: async (range) => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/stats/review-times', { query: { range } }))) as ReviewTimes,
      listEvalCandidates: async () => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/eval-candidates'))) as EvalCandidate[],
      createEvalCandidate: async (input) =>
        camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/eval-candidates', { method: 'POST', body: snake(input) }))) as EvalCandidate,
      deleteEvalCandidate: async (id) => { await request(`/api/v1/admin/eval-candidates/${id}`, { method: 'DELETE' }) },
      exportEvalCandidates: async () => await request<string>('/api/v1/admin/eval-candidates/export', { responseType: 'text' }),
      evals: async () => {
        // Metric names are ai-svc's own keys (recall@8, citation_validity): kept as written, not camel-cased.
        const raw = (await unwrap(request<{ data: { runs: { metrics: unknown }[]; targets: Record<string, { target: number; higher_is_better: boolean }> } & Record<string, unknown> }>('/api/v1/admin/evals')))
        const overview = camel({ ...raw, runs: raw.runs.map((r) => ({ ...r, metrics: null })), targets: {} }) as EvalOverview
        overview.runs.forEach((r, i) => { r.metrics = (raw.runs[i]?.metrics ?? null) as EvalRunRow['metrics'] })
        overview.targets = Object.fromEntries(Object.entries(raw.targets).map(([k, t]) => [k, { target: t.target, higherIsBetter: t.higher_is_better }]))
        return overview
      },
      evalRun: async (id) => {
        const raw = await unwrap(request<{ data: { metrics: unknown; items: unknown[] } & Record<string, unknown> }>(`/api/v1/admin/evals/${id}`))
        // Item data holds free-form fields from ai-svc; only the row fields are camel-cased.
        return { ...(camel({ ...raw, metrics: null, items: [] }) as EvalRunDetail), metrics: raw.metrics as EvalRunDetail['metrics'], items: raw.items as EvalItemResult[] }
      },
      estimateEval: async (route, model, items) =>
        camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/evals/estimate', { query: { route, model, items: String(items) } }))) as EvalEstimate,
      startEval: async (input) => {
        const raw = await unwrap(request<{ data: Record<string, unknown> }>('/api/v1/admin/evals', { method: 'POST', body: snake(input) }))
        return { ...(camel({ ...raw, metrics: null }) as EvalRunRow), metrics: null }
      },
      compareEvals: async (a, b) => {
        const raw = await unwrap(request<{ data: { a: Record<string, unknown>; b: Record<string, unknown>; rows: Record<string, unknown>[] } & Record<string, unknown> }>('/api/v1/admin/evals/compare', { query: { a, b } }))
        const side = (r: Record<string, unknown>) => ({ ...(camel({ ...r, metrics: null }) as EvalRunRow), metrics: r.metrics as EvalRunRow['metrics'] })
        const rows = raw.rows.map((r) => ({ ...(camel({ ...r, metric: '' }) as EvalCompareRow), metric: String(r.metric) }))
        return { ...(camel({ ...raw, a: null, b: null, rows: [] }) as EvalComparison), a: side(raw.a), b: side(raw.b), rows }
      },
      startEvalBatch: async (input) => {
        const raw = await unwrap(request<{ data: Record<string, unknown>[] }>('/api/v1/admin/evals/batches', { method: 'POST', body: snake(input) }))
        return raw.map((r) => ({ ...(camel({ ...r, metrics: null }) as EvalRunRow), metrics: null }))
      },
      cancelEvalBatch: async (batchId) => camel(await unwrap(request<{ data: unknown }>(`/api/v1/admin/evals/batches/${batchId}/cancel`, { method: 'POST' }))) as { canceled: number },
      compareManyEvals: async (ids) => {
        const raw = await unwrap(request<{ data: { runs: Record<string, unknown>[]; metrics: Record<string, unknown>[]; verdicts: Record<string, unknown>[] } }>(
          `/api/v1/admin/evals/compare-many?${ids.map((id) => `ids[]=${encodeURIComponent(id)}`).join('&')}`))
        // Metric names stay as written (e.g. `recall@8`): only the surrounding keys are camel-cased.
        const runs = raw.runs.map((r) => ({ ...(camel({ ...r, metrics: null }) as EvalRunRow), metrics: r.metrics as EvalRunRow['metrics'] }))
        const metrics = raw.metrics.map((m) => ({ ...(camel({ ...m, metric: '' }) as EvalMultiMetric), metric: String(m.metric) }))
        const verdicts = raw.verdicts.map((v) => ({ ...(camel({ ...v, regressions: [] }) as EvalMultiComparison['verdicts'][number]), regressions: (v.regressions as string[]) ?? [] }))
        return { runs, metrics, verdicts }
      },
      loadTests: async () => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/load-tests'))) as LoadTestOverview,
      loadTest: async (id) => camel(await unwrap(request<{ data: unknown }>(`/api/v1/admin/load-tests/${id}`))) as LoadTestRun,
      startLoadTest: async (params) => camel(await unwrap(request<{ data: unknown }>('/api/v1/admin/load-tests', { method: 'POST', body: params }))) as LoadTestRun,
    },
    dc: createDcHttpApi(request),
    dcOversight: createDcOversightHttpApi(request),
    nda: createNdaHttpApi(request),
    team: createTeamHttpApi(request),
    security: createSecurityHttpApi(request),
  }
}
