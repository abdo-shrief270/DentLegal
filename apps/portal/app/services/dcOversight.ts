// Laravel client for the Dental Consent oversight routes (docs/dental-consent-api.md §12.5;
// Consent/Http/Controllers/Admin/AdminOversightController). These normalisers are the only place that reads the payloads.
// Map keys that are API values (statuses, file kinds, metadata keys) are kept as they come, never camelCased.
//
//   GET /overview                 → {data: {clinics, doctors, staff, consents_by_status: {draft: n, …}, signed_last_30_days,
//                                    pending_proposals, storage: {files, bytes, by_kind: {final_pdf: {files, bytes}, …}}}}
//   GET /clinics?q=&cursor=       → {data: [{id, name_ar, name_en, city, status, is_demo, members_count, doctors_count,
//                                    consents_count, storage_bytes, created_at}], meta: {next_cursor}}
//   PATCH /clinics/{id} {is_demo}   → {data: {id, is_demo}}
//   GET /audit?consent_number=&event=a,b&from=&to=&cursor=
//                                 → {data: [{id, consent_number, clinic_name, clinic_name_en, event, actor: {id, name, role} | null,
//                                    occurred_at, metadata}], meta: {next_cursor}}
//   GET /audit/chain/{number}     → {data: {consent_number, clinic_name, ok, events, checked, first_break_id, reason}}; 404 not_found
//   GET /settings                 → {data: {digital_signature_provider: {id, configured}, docgen: {reachable, status, version,
//                                    components: {tesseract, weasyprint}}, retention: {exam_sheet}}}
import type { DcRequest } from './dc'
import type { DcAuditFilters, DcAuditRow, DcChainResult, DcClinicRow, DcOversightApi, DcOversightSettings, DcOverview, DcStorageCount } from '~/types/dcOversight'

const BASE = '/api/v1/admin/dc'

type Raw = Record<string, unknown>
const obj = (v: unknown): Raw => (v && typeof v === 'object' && !Array.isArray(v) ? v as Raw : {})
const str = (v: unknown): string | null => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : null)
const int = (v: unknown): number => (typeof v === 'number' && Number.isFinite(v) ? v : Number(v) || 0)
const counts = (v: unknown): Record<string, number> => Object.fromEntries(Object.entries(obj(v)).map(([k, n]) => [k, int(n)]))
const storage = (v: unknown): DcStorageCount => ({ files: int(obj(v).files), bytes: int(obj(v).bytes) })

export function toOverview(raw: unknown): DcOverview {
  const r = obj(raw)
  const s = obj(r.storage)
  return {
    clinics: int(r.clinics),
    doctors: int(r.doctors),
    staff: int(r.staff),
    consentsByStatus: counts(r.consents_by_status),
    signedLast30Days: int(r.signed_last_30_days),
    pendingProposals: int(r.pending_proposals),
    storage: { ...storage(s), byKind: Object.fromEntries(Object.entries(obj(s.by_kind)).map(([k, v]) => [k, storage(v)])) },
  }
}

export function toClinicRow(raw: unknown): DcClinicRow {
  const r = obj(raw)
  return {
    id: str(r.id) ?? '',
    nameAr: str(r.name_ar) ?? '',
    nameEn: str(r.name_en),
    city: str(r.city),
    status: str(r.status) ?? 'active',
    isDemo: r.is_demo === true,
    membersCount: int(r.members_count),
    doctorsCount: int(r.doctors_count),
    consentsCount: int(r.consents_count),
    storageBytes: int(r.storage_bytes),
    createdAt: str(r.created_at),
  }
}

export function toAuditRow(raw: unknown): DcAuditRow {
  const r = obj(raw)
  const actor = r.actor && typeof r.actor === 'object' ? obj(r.actor) : null
  return {
    id: int(r.id),
    consentNumber: str(r.consent_number) ?? '',
    clinicName: str(r.clinic_name) ?? '',
    clinicNameEn: str(r.clinic_name_en),
    event: str(r.event) ?? '',
    actor: actor ? { id: str(actor.id), name: str(actor.name), role: str(actor.role) } : null,
    occurredAt: str(r.occurred_at) ?? '',
    metadata: obj(r.metadata),
  }
}

export function toChainResult(raw: unknown): DcChainResult {
  const r = obj(raw)
  return {
    consentNumber: str(r.consent_number) ?? '',
    clinicName: str(r.clinic_name) ?? '',
    ok: r.ok === true,
    events: int(r.events),
    checked: int(r.checked),
    firstBreakId: r.first_break_id == null ? null : int(r.first_break_id),
    reason: str(r.reason),
  }
}

export function toSettings(raw: unknown): DcOversightSettings {
  const r = obj(raw)
  const p = obj(r.digital_signature_provider)
  const d = obj(r.docgen)
  const c = obj(d.components)
  return {
    signatureProvider: { id: str(p.id) ?? 'none', configured: p.configured === true },
    docgen: { reachable: d.reachable === true, status: str(d.status), version: str(d.version), components: { tesseract: str(c.tesseract), weasyprint: str(c.weasyprint) } },
    retention: { examSheet: str(obj(r.retention).exam_sheet) ?? 'indefinite' },
  }
}

/**
 * Event names that mean the same step: the trail keeps the spelling it was written with, and the contract (§12.6)
 * says `finalized` where the first back end wrote `finalised`. Filtering by one asks for both.
 */
export const DC_EVENT_ALIASES: Record<string, string[]> = { finalized: ['finalised'], finalised: ['finalized'] }

/** The audit filters as query parameters; empty ones are left out. */
export function auditQuery(f: DcAuditFilters): Record<string, string> {
  const q: Record<string, string> = {}
  const number = f.consentNumber?.trim().toUpperCase()
  if (number) q.consent_number = number
  if (f.events?.length) q.event = [...new Set(f.events.flatMap((e) => [e, ...(DC_EVENT_ALIASES[e] ?? [])]))].join(',')
  if (f.from) q.from = f.from
  if (f.to) q.to = f.to
  return q
}

export const CLINICS_PER_PAGE = 25
export const AUDIT_PER_PAGE = 50

export function createDcOversightHttpApi(request: DcRequest): DcOversightApi {
  const data = async (path: string, query?: Record<string, string>) => (await request<{ data: unknown }>(`${BASE}${path}`, query ? { query } : undefined)).data
  const page = async <T>(path: string, query: Record<string, string>, cursor: string | null | undefined, map: (raw: unknown) => T) => {
    const res = await request<{ data: unknown[]; meta?: { next_cursor?: string | null } }>(`${BASE}${path}`, { query: cursor ? { ...query, cursor } : query })
    return { rows: (Array.isArray(res.data) ? res.data : []).map(map), nextCursor: res.meta?.next_cursor ?? null }
  }

  return {
    overview: async () => toOverview(await data('/overview')),
    listClinics: (q, cursor) => page('/clinics', { ...(q.trim() ? { q: q.trim() } : {}), per_page: String(CLINICS_PER_PAGE) }, cursor, toClinicRow),
    setClinicDemo: async (id, isDemo) => {
      const res = await request<{ data: { is_demo?: unknown } }>(`${BASE}/clinics/${encodeURIComponent(id)}`, { method: 'PATCH', body: { is_demo: isDemo } })
      return res.data?.is_demo === true
    },
    listAudit: (filters, cursor) => page('/audit', { ...auditQuery(filters), per_page: String(AUDIT_PER_PAGE) }, cursor, toAuditRow),
    checkChain: async (number) => toChainResult(await data(`/audit/chain/${encodeURIComponent(number.trim().toUpperCase())}`)),
    settings: async () => toSettings(await data('/settings')),
  }
}
