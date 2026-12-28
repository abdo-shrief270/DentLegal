// Laravel client for «الأمان والمراقبة» (backend Security module, AdminSecurityController). These normalisers are the
// only place that reads the payloads.
//
//   GET /events?type=&severity=&from=&to=&page=  → {data: [{id, type, severity, user: {id, name, role}|null, ip, details, created_at}],
//                                                  meta: {page, per_page, total, last_page}}
//   GET /summary  → {data: {last_24h: {total, high, medium, low}, last_7d: {…}, by_type_7d: {type: n}, types: [{value, label, severity}]}}
//   GET /health   → {data: {status: ok|fail, checks: {db, redis, queue, ai, docgen, disk: ok|fail}, checked_at}}
import type { DcRequest } from './dc'
import type { HealthSnapshot, SecurityApi, SecurityEventRow, SecuritySeverity, SecuritySummary, SeverityCounts } from '~/types/security'
import { eventQuery } from '~/utils/security'

const BASE = '/api/v1/admin/security'

type Raw = Record<string, unknown>
const obj = (v: unknown): Raw => (v && typeof v === 'object' && !Array.isArray(v) ? v as Raw : {})
const str = (v: unknown): string | null => (typeof v === 'string' ? v : typeof v === 'number' ? String(v) : null)
const int = (v: unknown): number => (typeof v === 'number' && Number.isFinite(v) ? v : Number(v) || 0)
const SEVERITIES: SecuritySeverity[] = ['low', 'medium', 'high']

export function toEvent(raw: unknown): SecurityEventRow {
  const r = obj(raw)
  const u = r.user ? obj(r.user) : null
  return {
    id: int(r.id),
    type: str(r.type) ?? '',
    severity: SEVERITIES.includes(r.severity as SecuritySeverity) ? r.severity as SecuritySeverity : 'low',
    user: u ? { id: str(u.id) ?? '', name: str(u.name), role: str(u.role) } : null,
    ip: str(r.ip),
    details: obj(r.details),
    createdAt: str(r.created_at) ?? '',
  }
}

const counts = (raw: unknown): SeverityCounts => {
  const r = obj(raw)
  return { total: int(r.total), high: int(r.high), medium: int(r.medium), low: int(r.low) }
}

export function toSummary(raw: unknown): SecuritySummary {
  const r = obj(raw)
  return {
    last24h: counts(r.last_24h),
    last7d: counts(r.last_7d),
    byType7d: Object.fromEntries(Object.entries(obj(r.by_type_7d)).map(([k, v]) => [k, int(v)])),
    types: (Array.isArray(r.types) ? r.types : []).map((t) => {
      const x = obj(t)
      return { value: str(x.value) ?? '', label: str(x.label) ?? '', severity: SEVERITIES.includes(x.severity as SecuritySeverity) ? x.severity as SecuritySeverity : 'low' }
    }),
  }
}

export function toHealth(raw: unknown): HealthSnapshot {
  const r = obj(raw)
  const checks = Object.fromEntries(Object.entries(obj(r.checks)).map(([k, v]) => [k, v === 'ok' ? 'ok' as const : 'fail' as const]))
  return { status: r.status === 'ok' ? 'ok' : 'fail', checks, checkedAt: str(r.checked_at) ?? '' }
}

export function createSecurityHttpApi(request: DcRequest): SecurityApi {
  return {
    async events(filters) {
      const res = obj(await request<unknown>(`${BASE}/events`, { query: eventQuery(filters) }))
      const meta = obj(res.meta)
      return { events: (Array.isArray(res.data) ? res.data : []).map(toEvent), page: int(meta.page) || 1, lastPage: int(meta.last_page) || 1, total: int(meta.total) }
    },
    summary: async () => toSummary(obj(await request<unknown>(`${BASE}/summary`)).data),
    health: async () => toHealth(obj(await request<unknown>(`${BASE}/health`)).data),
  }
}
