// Laravel client for the Dental Consent template administration routes (/api/v1/admin/dc, docs/dental-consent-api.md §6;
// backend/routes/api.php, Consent/Http/Controllers/Admin). The payloads are snake_case; the dashboard types are camelCase.
import { ApiError } from '~/types/client'
import type { DcAdminApi, DcEditPolicy, DcFieldWarning, DcImportIssue, DcProcedure, DcProposalAcceptResult, DcProposalBlock, DcProposalChange, DcProposalDetail, DcProposalRow, DcProposalStatus, DcSection, DcSectionType, DcSpecialty, DcTemplateDetail, DcTemplateRow, DcVersion, DcVersionStatus } from '~/types/dc'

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
 * Template change proposals (docs/dental-consent-api.md §10, "Portal"). The back end's response shape is not final; this
 * is the shape assumed here, and the three functions below are the only place that reads it.
 *
 *   GET  /proposals?status=pending|accepted|rejected   → {data: [ProposalRow], meta: {next_cursor}}
 *   GET  /proposals/{id}                               → {data: ProposalRow & {blocks: [Block]}}
 *   POST /proposals/{id}/accept {note: string|null}    → {data: {proposal: ProposalRow & {blocks}, version: {id, template_id, version_no, status: "draft"}}}
 *                                                        409 version_draft_exists (details.version_id), 409 proposal_decided
 *   POST /proposals/{id}/reject {note: string}         → {data: ProposalRow & {blocks}}; 422 validation_failed (note), 409 proposal_decided
 *
 *   ProposalRow = {id, status, template: {id, code, title_ar, title_en}, base_version: {id, version_no} | null,
 *                  consent: {id, number} | null, doctor: {id, name}, clinic: {id, name} | null, note, blocks_count,
 *                  submitted_at, decided_at, decided_by: {id, name} | null, decision_note, result_version_id}
 *   Block       = {key, section_id, section_type, edit_policy, change: "modified"|"added"|"removed",
 *                  original: {ar, en}, proposed: {ar, en}, reason}
 *
 * Tolerated variants: `created_at` for `submitted_at`, `proposed_by` for `doctor`, `consent_number` for `consent.number`,
 * flat `original_ar`/`proposed_ar` fields, and a missing `blocks_count` (counted from `blocks`).
 */
type Raw = Record<string, unknown>
const obj = (v: unknown): Raw | null => (v && typeof v === 'object' && !Array.isArray(v) ? v as Raw : null)
const str = (v: unknown): string | null => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : null)
const named = (v: unknown) => { const o = obj(v); return o ? { id: str(o.id) ?? '', name: str(o.name) ?? '' } : null }

export function toProposalRow(raw: unknown): DcProposalRow {
  const r = obj(raw) ?? {}
  const t = obj(r.template) ?? {}
  const base = obj(r.base_version)
  const consent = obj(r.consent)
  const number = str(consent?.number) ?? str(r.consent_number)
  return {
    id: str(r.id) ?? '',
    status: (str(r.status) ?? 'pending') as DcProposalStatus,
    template: { id: str(t.id) ?? str(r.template_id) ?? '', code: str(t.code) ?? '', titleAr: str(t.title_ar) ?? '', titleEn: str(t.title_en) ?? '' },
    baseVersion: base ? { id: str(base.id) ?? '', versionNo: Number(base.version_no ?? 0) } : null,
    consent: number ? { id: str(consent?.id) ?? str(r.consent_id) ?? '', number } : null,
    doctor: named(r.doctor) ?? named(r.proposed_by) ?? { id: '', name: '' },
    clinic: named(r.clinic),
    note: str(r.note),
    blocksCount: typeof r.blocks_count === 'number' ? r.blocks_count : Array.isArray(r.blocks) ? r.blocks.length : 0,
    submittedAt: str(r.submitted_at) ?? str(r.created_at) ?? '',
    decidedAt: str(r.decided_at),
    decidedBy: named(r.decided_by),
    decisionNote: str(r.decision_note),
    resultVersionId: str(r.result_version_id),
  }
}

export function toProposalDetail(raw: unknown): DcProposalDetail {
  const r = obj(raw) ?? {}
  const blocks = (Array.isArray(r.blocks) ? r.blocks : []).map((b): DcProposalBlock => {
    const o = obj(b) ?? {}
    const original = obj(o.original) ?? {}
    const proposed = obj(o.proposed) ?? {}
    return {
      key: str(o.key) ?? '',
      sectionId: str(o.section_id),
      sectionType: str(o.section_type) as DcSectionType | null,
      editPolicy: str(o.edit_policy) as DcEditPolicy | null,
      change: (str(o.change) ?? 'modified') as DcProposalChange,
      originalAr: str(original.ar) ?? str(o.original_ar) ?? '',
      originalEn: str(original.en) ?? str(o.original_en) ?? '',
      proposedAr: str(proposed.ar) ?? str(o.proposed_ar) ?? '',
      proposedEn: str(proposed.en) ?? str(o.proposed_en) ?? '',
      reason: str(o.reason),
    }
  })
  return { ...toProposalRow(r), blocksCount: typeof r.blocks_count === 'number' ? r.blocks_count : blocks.length, blocks }
}

export function toProposalAccept(raw: unknown): DcProposalAcceptResult {
  const r = obj(raw) ?? {}
  const v = obj(r.version) ?? {}
  const proposal = toProposalDetail(r.proposal ?? {})
  const versionId = str(v.id) ?? str(r.version_id) ?? proposal.resultVersionId ?? ''
  return {
    proposal: { ...proposal, resultVersionId: proposal.resultVersionId ?? (versionId || null) },
    version: { id: versionId, templateId: str(v.template_id) ?? proposal.template.id, versionNo: Number(v.version_no ?? 0), status: (str(v.status) ?? 'draft') as DcVersionStatus },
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
    createTemplate: (input) => one<DcTemplateDetail>('/templates', { method: 'POST', body: toSnake({ ...input, selectable: input.kind === 'module' ? false : input.selectable }) }),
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
    listProposals: async (status) => (await pages('/proposals', { status })).map(toProposalRow),
    getProposal: async (id) => toProposalDetail((await request<{ data: unknown }>(`${BASE}/proposals/${id}`)).data),
    acceptProposal: async (id, note) => toProposalAccept((await request<{ data: unknown }>(`${BASE}/proposals/${id}/accept`, { method: 'POST', body: { note: note?.trim() || null } })).data),
    rejectProposal: async (id, note) => toProposalDetail((await request<{ data: unknown }>(`${BASE}/proposals/${id}/reject`, { method: 'POST', body: { note: note.trim() } })).data),
  }
}
