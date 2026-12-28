// Fake /api/v1/admin/security routes for the dashboard's mock mode, with the server's filters, paging and counts
// (AdminSecurityController). Synthetic events, people and addresses; dates relative to now.
import type { HealthSnapshot, SecurityApi, SecurityEventRow, SecuritySeverity } from '~/types/security'
import { EVENT_LABELS } from '~/utils/security'

const PER_PAGE = 50
const HOUR = 3_600_000

const SEVERITY_OF: Record<string, SecuritySeverity> = {
  login_failures_ip: 'high', two_factor_failures: 'high', code_brute_force: 'high', admin_role_changed: 'high',
  account_locked: 'medium', recovery_code_used: 'medium', access_denied_burst: 'medium', new_device: 'medium', ai_settings_changed: 'medium', ai_usage_spike: 'medium',
  password_reset: 'low', content_published: 'low',
}

export function seedSecurityEvents(now = Date.now()): SecurityEventRow[] {
  const dentist = { id: '0194c000-0000-7000-8000-000000000101', name: 'د. سلمى التجريبية', role: 'dentist' }
  const admin = { id: '0194c000-0000-7000-8000-000000000001', name: 'مدير المنصة (تجريبي)', role: 'admin' }
  const lawyer = { id: '0194c000-0000-7000-8000-000000000201', name: 'أ. ليلى المراجِعة', role: 'lawyer' }
  const rows: Omit<SecurityEventRow, 'id'>[] = [
    { type: 'login_failures_ip', severity: 'high', user: null, ip: '10.20.0.7', details: { surface: 'app', failures: 10, window_minutes: 10 }, createdAt: '' },
    { type: 'account_locked', severity: 'medium', user: dentist, ip: '10.20.0.7', details: { surface: 'app', failures: 5, level: 1, lock_minutes: 5, known_account: true }, createdAt: '' },
    { type: 'new_device', severity: 'medium', user: admin, ip: '10.20.1.4', details: { role: 'admin', device_hash: 'a1b2c3d4e5f60718', device: 'mozilla/. (windows nt .; win; x; rv:.) gecko/ firefox/.' }, createdAt: '' },
    { type: 'content_published', severity: 'low', user: admin, ip: '10.20.1.4', details: { action: 'nda.published', subject_type: 'NdaVersion' }, createdAt: '' },
    { type: 'ai_usage_spike', severity: 'medium', user: dentist, ip: null, details: { period: 'hour', credits: 340, threshold: 300, requests: 21 }, createdAt: '' },
    { type: 'code_brute_force', severity: 'high', user: null, ip: '10.20.5.9', details: { kind: 'activation', scope: 'ip', failures: 5, window_minutes: 10 }, createdAt: '' },
    { type: 'two_factor_failures', severity: 'high', user: lawyer, ip: '10.20.2.2', details: { failures: 5, window_minutes: 10 }, createdAt: '' },
    { type: 'password_reset', severity: 'low', user: dentist, ip: '10.20.1.4', details: { action: 'auth.access_code_issued', actor_id: admin.id }, createdAt: '' },
    { type: 'admin_role_changed', severity: 'high', user: admin, ip: '10.20.1.4', details: { action: 'invitation.created', role: 'admin' }, createdAt: '' },
    { type: 'access_denied_burst', severity: 'medium', user: null, ip: '10.20.9.1', details: { denials: 30, last_status: 401, last_code: 'unauthenticated', window_minutes: 10 }, createdAt: '' },
    { type: 'ai_settings_changed', severity: 'medium', user: admin, ip: '10.20.1.4', details: { action: 'ai.spend_limit_updated' }, createdAt: '' },
  ]
  // Spread over the last ten days, newest first; the first three within the last day.
  const hoursAgo = [0.5, 3, 9, 30, 52, 75, 100, 130, 170, 200, 240]
  return rows.map((r, i) => ({ ...r, id: rows.length - i, severity: SEVERITY_OF[r.type] ?? r.severity, createdAt: new Date(now - hoursAgo[i]! * HOUR).toISOString() }))
}

export function createSecurityMocks(wait: (ms?: number) => Promise<void>, now = Date.now()): SecurityApi {
  const events = seedSecurityEvents(now)
  const counts = (hours: number) => {
    const since = now - hours * HOUR
    const within = events.filter((e) => Date.parse(e.createdAt) >= since)
    return { total: within.length, high: within.filter((e) => e.severity === 'high').length, medium: within.filter((e) => e.severity === 'medium').length, low: within.filter((e) => e.severity === 'low').length }
  }
  return {
    async events(f = {}) {
      await wait()
      const from = f.from ? Date.parse(`${f.from}T00:00:00+03:00`) : -Infinity
      const to = f.to ? Date.parse(`${f.to}T00:00:00+03:00`) + 24 * HOUR : Infinity
      const rows = events.filter((e) => (!f.type || e.type === f.type) && (!f.severity || e.severity === f.severity)
        && Date.parse(e.createdAt) >= from && Date.parse(e.createdAt) < to)
      const page = Math.max(1, f.page ?? 1)
      return { events: JSON.parse(JSON.stringify(rows.slice((page - 1) * PER_PAGE, page * PER_PAGE))), page, lastPage: Math.max(1, Math.ceil(rows.length / PER_PAGE)), total: rows.length }
    },
    async summary() {
      await wait()
      const byType7d: Record<string, number> = {}
      for (const e of events.filter((x) => Date.parse(x.createdAt) >= now - 168 * HOUR)) byType7d[e.type] = (byType7d[e.type] ?? 0) + 1
      return {
        last24h: counts(24), last7d: counts(168), byType7d,
        types: Object.entries(EVENT_LABELS).map(([value, label]) => ({ value, label, severity: SEVERITY_OF[value] ?? 'low' })),
      }
    },
    async health(): Promise<HealthSnapshot> {
      await wait()
      return { status: 'ok', checks: { db: 'ok', redis: 'ok', queue: 'ok', ai: 'ok', docgen: 'ok', disk: 'ok' }, checkedAt: new Date().toISOString() }
    },
  }
}
