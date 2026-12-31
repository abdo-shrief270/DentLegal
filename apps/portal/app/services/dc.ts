// Laravel client for the Dental Consent template administration routes (/api/v1/admin/dc, docs/dental-consent-api.md §6;
// apps/api/routes/api.php, Consent/Http/Controllers/Admin). The payloads are snake_case; the dashboard types are camelCase.
import { ApiError } from '~/types/client'
import type { DcAdminApi, DcFieldWarning, DcImportIssue, DcProcedure, DcContentProblem, DcProposalAcceptResult, DcProposalDetail, DcProposalItem, DcProposalRow, DcProposalStatus, DcSection, DcSectionType, DcSpecialty, DcTemplateDetail, DcTemplateRow, DcVersion } from '~/types/dc'
import { DC_NEVER_SELECTABLE } from '~/types/dc'

export type DcRequest = <T>(path: string, options?: { method?: 'GET' | 'POST' | 'PUT' | 'PATCH' | 'DELETE'; body?: unknown; query?: Record<string, string> }) => Promise<T>

const BASE = '/api/v1/admin/dc'

export const toCamel = (v: unknown): unknown => Array.isArray(v) ? v.map(toCamel)
  : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k.replace(/_([a-z])/g, (_, c: string) => c.toUpperCase()), toCamel(x)]))
    : v
export const toSnake = (v: unknown): unknown => Array.isArray(v) ? v.map(toSnake)
  : v && typeof v === 'object' ? Object.fromEntries(Object.entries(v).map(([k, x]) => [k.replace(/[A-Z]/g, (c) => `_${c.toLowerCase()}`), toSnake(x)]))
    : v

/** Import findings come as `{line, message}` (1-based lines); a bare string (no line) is accepted too. */
export function normalizeIssues(list: unknown): DcImportIssue[] {
  if (!Array.isArray(list)) return []
  return list.map((item) => typeof item === 'string'
    ? { line: null, message: item }
    : { line: typeof (item as DcImportIssue).line === 'number' ? (item as DcImportIssue).line : null, message: String((item as DcImportIssue).message ?? '') })
}

/** The section list as the PUT expects it: no ids, ordinals 1..n in the given order. */
export function sectionsPayload(sections: DcSection[]): unknown[] {
  return sections.map(({ id: _id, ...s }, i) => toSnake({ ...s, ordinal: i + 1, dedupeKey: s.dedupeKey?.trim() || null }))
}

/*
 * Template change proposals (docs/dental-consent-api.md §10, "Details settled while building", and
 * Consent/Customization/TemplateProposals::summary|detail). The three functions below are the only place that reads
 * these payloads.
 *
 *   GET  /proposals?status=&per_page=&cursor=  → {data: [Summary], meta: {next_cursor}}, newest first
 *   GET  /proposals/{id}                       → {data: Detail}
 *   POST /proposals/{id}/accept {note?}        → {data: Detail, meta: {content_problems: [{field, code, message}]}}
 *        409 version_draft_exists (details.version_id), template_retired, proposal_outdated (details.block_key),
 *        proposal_not_pending (details.status)
 *   POST /proposals/{id}/reject {note?}        → {data: Detail}; 409 proposal_not_pending
 *
 *   Summary = {id, status, template: {id, code, title_ar, title_en}, version: {id, version_no}, items_count, note,
 *              proposed_by: {id, name}, created_at, decided_by: {id, name} | null, decided_at, decision_note,
 *              result_version_id}
 *   Detail  = Summary & {items: [{block_key, section_id, section_ordinal, section_type, lang, original_text,
 *              proposed_text, diff: [{op, text}]}]}
 */
type Raw = Record<string, unknown>
const obj = (v: unknown): Raw | null => (v && typeof v === 'object' && !Array.isArray(v) ? v as Raw : null)
const str = (v: unknown): string | null => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : null)
const named = (v: unknown) => { const o = obj(v); return o ? { id: str(o.id) ?? '', name: str(o.name) ?? '' } : null }

export function toProposalRow(raw: unknown): DcProposalRow {
  const r = obj(raw) ?? {}
  const t = obj(r.template) ?? {}
  const version = obj(r.version)
  return {
    id: str(r.id) ?? '',
    status: (str(r.status) ?? 'pending') as DcProposalStatus,
    template: { id: str(t.id) ?? '', code: str(t.code) ?? '', titleAr: str(t.title_ar) ?? '', titleEn: str(t.title_en) ?? '' },
    baseVersion: version ? { id: str(version.id) ?? '', versionNo: Number(version.version_no ?? 0) } : null,
    doctor: named(r.proposed_by) ?? { id: '', name: '' },
    note: str(r.note),
    itemsCount: typeof r.items_count === 'number' ? r.items_count : Array.isArray(r.items) ? r.items.length : 0,
    submittedAt: str(r.created_at) ?? '',
    decidedAt: str(r.decided_at),
    decidedBy: named(r.decided_by),
    decisionNote: str(r.decision_note),
    resultVersionId: str(r.result_version_id),
  }
}

export function toProposalDetail(raw: unknown): DcProposalDetail {
  const r = obj(raw) ?? {}
  const items = (Array.isArray(r.items) ? r.items : []).map((x): DcProposalItem => {
    const o = obj(x) ?? {}
    const diff = Array.isArray(o.diff)
      ? o.diff.map((d) => obj(d) ?? {}).map((d) => ({ op: str(d.op) as 'equal' | 'insert' | 'delete', text: str(d.text) ?? '' }))
      : null
    return {
      blockKey: str(o.block_key) ?? '',
      sectionId: str(o.section_id),
      sectionOrdinal: Number(o.section_ordinal ?? 0),
      sectionType: str(o.section_type) as DcSectionType,
      lang: str(o.lang) === 'en' ? 'en' : 'ar',
      originalText: str(o.original_text) ?? '',
      proposedText: str(o.proposed_text) ?? '',
      diff,
    }
  })
  return { ...toProposalRow(r), items }
}

export function toProposalAccept(res: { data: unknown; meta?: unknown }): DcProposalAcceptResult {
  const problems = obj(res.meta)?.content_problems
  return {
    proposal: toProposalDetail(res.data),
    contentProblems: (Array.isArray(problems) ? problems : []).map((p): DcContentProblem => {
      const o = obj(p) ?? {}
      return { field: str(o.field) ?? '', code: str(o.code) ?? '', message: str(o.message) ?? '' }
    }),
  }
}

export function createDcHttpApi(request: DcRequest): DcAdminApi {
  const one = async <T>(path: string, options?: Parameters<DcRequest>[1]) => toCamel((await request<{ data: unknown }>(`${BASE}${path}`, options)).data) as T
  // Cursor pagination: the portal lists are small, so every page is read.
  const pages = async (path: string, query: Record<string, string> = {}) => {
    const rows: unknown[] = []
    let cursor: string | null = null
    do {
      const res: { data: unknown[]; meta?: { next_cursor?: string | null } } = await request(`${BASE}${path}`, { query: cursor ? { ...query, cursor } : query })
      rows.push(...res.data)
      cursor = res.meta?.next_cursor ?? null
    } while (cursor)
    return rows
  }
  const all = async <T>(path: string, query: Record<string, string> = {}) => toCamel(await pages(path, query)) as T[]
  const compact = (q: Record<string, string | null | undefined>) =>
    Object.fromEntries(Object.entries(q).filter((e): e is [string, string] => !!e[1]))

  return {
    listSpecialties: () => all<DcSpecialty>('/specialties'),
    createSpecialty: (input) => one('/specialties', { method: 'POST', body: toSnake(input) }),
    updateSpecialty: (id, patch) => one(`/specialties/${id}`, { method: 'PATCH', body: toSnake(patch) }),
    listProcedures: (specialtyId) => all<DcProcedure>('/procedures', compact({ specialty_id: specialtyId })),
    createProcedure: (input) => one('/procedures', { method: 'POST', body: toSnake(input) }),
    updateProcedure: (id, patch) => one(`/procedures/${id}`, { method: 'PATCH', body: toSnake(patch) }),
    listTemplates: (f) => all<DcTemplateRow>('/templates', compact({ kind: f.kind, specialty_id: f.specialtyId, status: f.status, q: f.q?.trim(), per_page: '200' })),
    createTemplate: (input) => one<DcTemplateDetail>('/templates', { method: 'POST', body: toSnake({ ...input, selectable: DC_NEVER_SELECTABLE.includes(input.kind) ? false : input.selectable }) }),
    getTemplate: (id) => one(`/templates/${id}`),
    updateTemplate: (id, patch) => one(`/templates/${id}`, { method: 'PATCH', body: toSnake(patch) }),
    retireTemplate: (id) => one(`/templates/${id}/retire`, { method: 'POST' }),
    newDraftVersion: (templateId) => one<DcVersion>(`/templates/${templateId}/versions`, { method: 'POST' }),
    getVersion: (id) => one(`/versions/${id}`),
    async saveSections(id, input) {
      const res = await request<{ data: unknown; meta?: { warnings?: unknown } }>(`${BASE}/versions/${id}/sections`, {
        method: 'PUT', body: { ...(input.layout ? { layout: input.layout } : {}), sections: sectionsPayload(input.sections) },
      })
      return { version: toCamel(res.data) as DcVersion, warnings: (Array.isArray(res.meta?.warnings) ? res.meta.warnings : []) as DcFieldWarning[] }
    },
    publishVersion: (id, input) => one(`/versions/${id}/publish`, { method: 'POST', body: toSnake(input) }),
    async importTemplate(text, dryRun) {
      try {
        const res = toCamel((await request<{ data: unknown }>(`${BASE}/import`, { method: 'POST', body: { text }, query: dryRun ? { dry_run: '1' } : {} })).data) as
          { templateId?: string | null; versionId?: string | null; code?: string | null; dryRun?: boolean; warnings?: unknown }
        return { templateId: res.templateId ?? null, versionId: res.versionId ?? null, code: res.code ?? null, dryRun: res.dryRun ?? dryRun, warnings: normalizeIssues(res.warnings) }
      } catch (e) {
        if (e instanceof ApiError && Array.isArray(e.details.errors)) {
          throw new ApiError(e.code, e.message, { ...e.details, errors: normalizeIssues(e.details.errors), warnings: normalizeIssues(e.details.warnings) })
        }
        throw e
      }
    },
    listProposals: async (status) => (await pages('/proposals', { status, per_page: '100' })).map(toProposalRow),
    getProposal: async (id) => toProposalDetail((await request<{ data: unknown }>(`${BASE}/proposals/${id}`)).data),
    acceptProposal: async (id, note) => toProposalAccept(await request<{ data: unknown; meta?: unknown }>(`${BASE}/proposals/${id}/accept`, { method: 'POST', body: { note: note?.trim() || null } })),
    rejectProposal: async (id, note) => toProposalDetail((await request<{ data: unknown }>(`${BASE}/proposals/${id}/reject`, { method: 'POST', body: { note: note?.trim() || null } })).data),
  }
}
