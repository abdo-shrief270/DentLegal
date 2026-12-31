// Pure helpers for «الأمان والمراقبة» (pages/admin/security.vue), unit-tested in tests/security.test.ts.
import type { HealthComponent, SecurityEventFilters, SecurityEventRow, SecuritySeverity } from '~/types/security'

export const SEVERITY: Record<SecuritySeverity, { label: string; badge: string }> = {
  high: { label: 'عالية', badge: 'b-red' },
  medium: { label: 'متوسطة', badge: 'b-amber' },
  low: { label: 'منخفضة', badge: 'b-gray' },
}

// The same labels as the backend's SecurityEventType::label(); the summary endpoint also sends them.
export const EVENT_LABELS: Record<string, string> = {
  login_failures_ip: 'محاولات دخول خاطئة متكررة من عنوان واحد',
  account_locked: 'إيقاف مؤقت لحساب بعد محاولات خاطئة',
  two_factor_failures: 'رموز تحقق ثنائي خاطئة متكررة',
  recovery_code_used: 'استخدام رمز استرداد للتحقق الثنائي',
  code_brute_force: 'تخمين رموز التفعيل أو التحقق',
  access_denied_burst: 'طلبات مرفوضة كثيرة (401/403)',
  new_device: 'دخول إلى البوابة من جهاز جديد',
  password_reset: 'إعادة تعيين كلمة مرور',
  admin_role_changed: 'تغيير على حسابات الإدارة أو صلاحياتها',
  ai_settings_changed: 'تغيير إعدادات الذكاء الاصطناعي',
  content_published: 'نشر محتوى (اتفاقية، قاعدة معرفة، قالب)',
  ai_usage_spike: 'استخدام غير معتاد للذكاء الاصطناعي',
}

export const eventLabel = (type: string): string => EVENT_LABELS[type] ?? type

export const HEALTH_LABELS: Record<HealthComponent, string> = {
  db: 'قاعدة البيانات',
  redis: 'Redis (الذاكرة المؤقتة)',
  queue: 'طوابير المهام (Horizon)',
  ai: 'خدمة الذكاء الاصطناعي',
  docgen: 'خدمة OCR وملفات PDF',
  disk: 'مساحة التخزين',
}

const KIND_LABELS: Record<string, string> = {
  activation: 'رمز تفعيل الطبيب', staff_activation: 'رمز تفعيل موظف العيادة', otp: 'رمز OTP', app_lock: 'قفل تطبيق الإقرارات',
}
const SURFACE_LABELS: Record<string, string> = { app: 'التطبيق', portal: 'البوابة' }
const ROLE_LABELS: Record<string, string> = { admin: 'مدير', lawyer: 'محامٍ', dentist: 'طبيب', clinic_staff: 'موظف عيادة' }

export const roleLabel = (role: string | null | undefined): string => (role ? ROLE_LABELS[role] ?? role : '—')

const n = (v: unknown): number | null => (typeof v === 'number' && Number.isFinite(v) ? v : null)
const s = (v: unknown): string | null => (typeof v === 'string' && v !== '' ? v : null)

/** One readable line of the event's details (counts, kinds, the audited action), never the raw JSON. */
export function describeEvent(e: Pick<SecurityEventRow, 'type' | 'details'>): string {
  const d = e.details
  const window = n(d.window_minutes)
  const within = window ? ` خلال ${window} دقائق` : ''
  switch (e.type) {
    case 'login_failures_ip':
      return `${n(d.failures) ?? '?'} محاولات خاطئة${within} (${SURFACE_LABELS[s(d.surface) ?? ''] ?? '—'})`
    case 'account_locked':
      return `إيقاف ${n(d.lock_minutes) ?? '?'} دقيقة · المرة ${n(d.level) ?? 1} · ${SURFACE_LABELS[s(d.surface) ?? ''] ?? '—'}${d.known_account === false ? ' · حساب غير موجود' : ''}`
    case 'two_factor_failures':
      return `${n(d.failures) ?? '?'} رموز خاطئة${within}`
    case 'code_brute_force':
      return `${KIND_LABELS[s(d.kind) ?? ''] ?? s(d.kind) ?? 'رمز'} · ${n(d.failures) ?? '?'} محاولات${within} · ${d.scope === 'ip' ? 'من عنوان واحد' : 'لحساب واحد'}`
    case 'access_denied_burst':
      return `${n(d.denials) ?? '?'} طلبًا مرفوضًا${within} (آخرها ${n(d.last_status) ?? ''}${s(d.last_code) ? ` ${d.last_code}` : ''})`
    case 'new_device':
      return `${s(d.device) ?? 'جهاز'}`
    case 'recovery_code_used':
      return n(d.remaining) !== null ? `تبقّى ${d.remaining} رموز استرداد` : 'رمز استرداد'
    case 'ai_usage_spike':
      return `${n(d.credits) ?? '?'} نقطة خلال ${d.period === 'day' ? '24 ساعة' : 'ساعة'} (الحد ${n(d.threshold) ?? '?'}) · ${n(d.requests) ?? '?'} طلبات`
    default:
      return [s(d.action), s(d.role) ? `الدور: ${roleLabel(s(d.role))}` : null].filter(Boolean).join(' · ') || '—'
  }
}

/** Where the admin goes next from an event, if anywhere. */
export function eventLink(e: Pick<SecurityEventRow, 'type' | 'user'>): { to: string; label: string } | null {
  if (e.type === 'ai_usage_spike') return e.user ? { to: `/admin/dentists/${e.user.id}`, label: 'سجل النقاط' } : { to: '/admin/ai-runs', label: 'سجل AI' }
  if (e.type === 'ai_settings_changed') return { to: '/admin/ai-settings', label: 'إعدادات AI' }
  if (e.type === 'content_published') return { to: '/admin/nda', label: 'المحتوى' }
  if ((e.type === 'account_locked' || e.type === 'password_reset') && e.user?.role === 'dentist') return { to: `/admin/dentists/${e.user.id}`, label: 'الطبيب' }
  return null
}

/** The API query for the filters: empty values are left out. */
export function eventQuery(f: SecurityEventFilters = {}): Record<string, string> {
  const q: Record<string, string> = {}
  if (f.type) q.type = f.type
  if (f.severity) q.severity = f.severity
  if (f.from) q.from = f.from
  if (f.to) q.to = f.to
  if (f.page && f.page > 1) q.page = String(f.page)
  return q
}
