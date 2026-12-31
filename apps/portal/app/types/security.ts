// «الأمان والمراقبة» (backend Security module, /api/v1/admin/security).

export type SecuritySeverity = 'low' | 'medium' | 'high'

export type SecurityEventType =
  | 'login_failures_ip' | 'account_locked' | 'two_factor_failures' | 'recovery_code_used' | 'code_brute_force'
  | 'access_denied_burst' | 'new_device' | 'password_reset' | 'admin_role_changed' | 'ai_settings_changed'
  | 'content_published' | 'ai_usage_spike'

export interface SecurityEventRow {
  id: number
  type: SecurityEventType | string
  severity: SecuritySeverity
  user: { id: string; name: string | null; role: string | null } | null
  ip: string | null
  details: Record<string, unknown>
  createdAt: string
}

export interface SecurityEventFilters {
  type?: string | null
  severity?: SecuritySeverity | null
  /** yyyy-mm-dd, inclusive */
  from?: string | null
  to?: string | null
  page?: number
}

export interface SecurityEventPage {
  events: SecurityEventRow[]
  page: number
  lastPage: number
  total: number
}

export interface SeverityCounts { total: number; high: number; medium: number; low: number }

export interface SecuritySummary {
  last24h: SeverityCounts
  last7d: SeverityCounts
  byType7d: Record<string, number>
  types: { value: string; label: string; severity: SecuritySeverity }[]
}

export type HealthComponent = 'db' | 'redis' | 'queue' | 'ai' | 'docgen' | 'disk'

export interface HealthSnapshot {
  status: 'ok' | 'fail'
  checks: Record<string, 'ok' | 'fail'>
  checkedAt: string
}

export interface SecurityApi {
  events(filters?: SecurityEventFilters): Promise<SecurityEventPage>
  summary(): Promise<SecuritySummary>
  health(): Promise<HealthSnapshot>
}
