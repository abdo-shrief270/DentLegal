// Laravel client for «اتفاقية عدم الإفصاح» (docs/nda-api.md; Nda/Http/Controllers/AdminNdaController). These
// normalisers are the only place that reads the payloads.
//
//   GET    /versions                 → {data: [{id, version, title, body_ar, body_en, content_sha256, published_at, status,
//                                       acceptances_count, created_by_name, published_by_name, created_at, updated_at}],
//                                       meta: {dentists_count}}
//   POST   /versions {title, body_ar, body_en}   → 201 {data: version}; 409 nda_draft_exists
//   PATCH  /versions/{id} {…}                    → {data: version}; 409 invalid_state once published
//   DELETE /versions/{id}                        → 204 (drafts only)
//   POST   /versions/{id}/publish                → {data: version}
//   GET    /acceptances?nda_version_id=&q=       → {data: [{id, version, nda_version_id, content_sha256, accepted_at, dentist_id,
//                                       dentist_name, signer_name, ip, user_agent, app_version, platform}]}
import type { DcRequest } from './dc'
import type { NdaAcceptanceFilters, NdaAcceptanceRow, NdaApi, NdaDraftInput, NdaOverview, NdaStatus, NdaVersionRow } from '~/types/nda'

const BASE = '/api/v1/admin/nda'

type Raw = Record<string, unknown>
const obj = (v: unknown): Raw => (v && typeof v === 'object' && !Array.isArray(v) ? v as Raw : {})
const str = (v: unknown): string | null => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : null)
const int = (v: unknown): number => (typeof v === 'number' && Number.isFinite(v) ? v : Number(v) || 0)
const STATUSES: NdaStatus[] = ['draft', 'current', 'superseded']

export function toVersion(raw: unknown): NdaVersionRow {
  const r = obj(raw)
  const status = STATUSES.includes(r.status as NdaStatus) ? r.status as NdaStatus : (r.published_at ? 'current' : 'draft')
  return {
    id: str(r.id) ?? '',
    version: int(r.version),
    title: str(r.title) ?? '',
    bodyAr: str(r.body_ar) ?? '',
    bodyEn: str(r.body_en),
    contentSha256: str(r.content_sha256),
    publishedAt: str(r.published_at),
    status,
    acceptancesCount: int(r.acceptances_count),
    createdByName: str(r.created_by_name),
    publishedByName: str(r.published_by_name),
    createdAt: str(r.created_at),
    updatedAt: str(r.updated_at),
  }
}

export function toAcceptance(raw: unknown): NdaAcceptanceRow {
  const r = obj(raw)
  return {
    id: int(r.id),
    version: int(r.version),
    ndaVersionId: str(r.nda_version_id) ?? '',
    contentSha256: str(r.content_sha256) ?? '',
    acceptedAt: str(r.accepted_at) ?? '',
    dentistId: str(r.dentist_id) ?? '',
    dentistName: str(r.dentist_name),
    signerName: str(r.signer_name),
    ip: str(r.ip),
    userAgent: str(r.user_agent),
    appVersion: str(r.app_version),
    platform: str(r.platform),
  }
}

const body = (input: NdaDraftInput) => ({ title: input.title, body_ar: input.bodyAr, body_en: input.bodyEn })

export function acceptanceQuery(filters: NdaAcceptanceFilters = {}): Record<string, string> {
  const query: Record<string, string> = {}
  if (filters.versionId) query.nda_version_id = filters.versionId
  if (filters.q?.trim()) query.q = filters.q.trim()
  return query
}

export function createNdaHttpApi(request: DcRequest): NdaApi {
  return {
    async versions(): Promise<NdaOverview> {
      const res = obj(await request<unknown>(`${BASE}/versions`))
      return { versions: (Array.isArray(res.data) ? res.data : []).map(toVersion), dentistsCount: int(obj(res.meta).dentists_count) }
    },
    createDraft: async (input) => toVersion(obj(await request<unknown>(`${BASE}/versions`, { method: 'POST', body: body(input) })).data),
    updateDraft: async (id, input) => toVersion(obj(await request<unknown>(`${BASE}/versions/${id}`, { method: 'PATCH', body: body(input) })).data),
    async deleteDraft(id) {
      await request<unknown>(`${BASE}/versions/${id}`, { method: 'DELETE' })
    },
    publish: async (id) => toVersion(obj(await request<unknown>(`${BASE}/versions/${id}/publish`, { method: 'POST' })).data),
    async acceptances(filters) {
      const res = obj(await request<unknown>(`${BASE}/acceptances`, { query: acceptanceQuery(filters) }))
      return (Array.isArray(res.data) ? res.data : []).map(toAcceptance)
    },
  }
}
