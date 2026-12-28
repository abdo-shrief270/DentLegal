import type { AdminPermission } from '~/types/api'
import type { IconName } from '~/utils/icons'
import { hasPermission } from '~/utils/permissions'

/** `permission`: the admin permission that opens the page (and its child pages); the API checks the same one. */
export interface NavItem { to: string; label: string; icon: IconName; exact?: boolean; also?: string[]; permission?: AdminPermission }
export interface NavGroup { id: string; title?: string; icon?: IconName; items: NavItem[] }

export const ADMIN_NAV: NavGroup[] = [
  { id: 'home', items: [{ to: '/admin', label: 'نظرة عامة', icon: 'grid', exact: true, permission: 'admin.access' }] },
  { id: 'ops', title: 'التشغيل', icon: 'briefcase', items: [
    { to: '/admin/dentists', label: 'الأطباء', icon: 'users', permission: 'admin.accounts.view' },
    { to: '/admin/lawyers', label: 'المحامون', icon: 'scale', permission: 'admin.accounts.view' },
    { to: '/admin/addons', label: 'باقات النقاط', icon: 'layers', permission: 'admin.credits.view' },
    { to: '/admin/review-times', label: 'زمن المراجعة', icon: 'hourglass', permission: 'admin.feedback.view' },
  ] },
  { id: 'content', title: 'المحتوى', icon: 'book', items: [
    { to: '/admin/knowledge', label: 'قاعدة المعرفة', icon: 'database', permission: 'admin.knowledge.manage' },
    { to: '/admin/nda', label: 'اتفاقية عدم الإفصاح', icon: 'lock', permission: 'admin.nda.manage' },
  ] },
  // Dental Consent: the template library of the second app on the platform (DENTAL_CONSENT_PLAN.md §10).
  { id: 'dc', title: 'الإقرارات', icon: 'fileCheck', items: [
    { to: '/admin/dc/overview', label: 'ملخص الإقرارات', icon: 'grid', permission: 'admin.clinics.view' },
    { to: '/admin/dc/templates', label: 'قوالب الإقرارات', icon: 'fileCheck', permission: 'admin.consent_library.manage' },
    { to: '/admin/dc/proposals', label: 'اقتراحات الأطباء', icon: 'pen', permission: 'admin.consent_library.manage' },
    { to: '/admin/dc/catalogue', label: 'التخصصات والإجراءات', icon: 'stethoscope', permission: 'admin.consent_library.manage' },
    { to: '/admin/dc/import', label: 'استيراد قالب', icon: 'upload', permission: 'admin.consent_library.manage' },
    { to: '/admin/dc/clinics', label: 'العيادات', icon: 'building', permission: 'admin.clinics.view' },
    { to: '/admin/dc/audit', label: 'سجل الإقرارات', icon: 'history', permission: 'admin.audit.view' },
    { to: '/admin/dc/settings', label: 'الإعدادات', icon: 'settings', permission: 'admin.settings.manage' },
  ] },
  { id: 'quality', title: 'الجودة', icon: 'checkCircle', items: [
    { to: '/admin/ratings', label: 'تقييمات الأطباء', icon: 'checkCircle', permission: 'admin.feedback.view' },
    { to: '/admin/feedback', label: 'الملاحظات', icon: 'chats', permission: 'admin.feedback.view' },
  ] },
  { id: 'ai', title: 'الذكاء الاصطناعي', icon: 'sparkles', items: [
    { to: '/admin/ai-runs', label: 'سجل AI', icon: 'sparkles', permission: 'admin.ai_log.view' },
    { to: '/admin/ai-costs', label: 'تكاليف AI', icon: 'activity', permission: 'admin.ai_spend.view' },
    { to: '/admin/ai-settings', label: 'نماذج AI', icon: 'settings', permission: 'admin.settings.manage' },
    { to: '/admin/evals', label: 'Evals', icon: 'chart', permission: 'admin.settings.manage' },
    { to: '/admin/eval-questions', label: 'أسئلة الـ Evals', icon: 'listChecks', permission: 'admin.settings.manage' },
    { to: '/admin/load-tests', label: 'Load test', icon: 'zap', permission: 'admin.settings.manage' },
  ] },
  // «المشرفون والصلاحيات»: admin accounts and roles (super admins).
  { id: 'access', title: 'المشرفون', icon: 'shield', items: [
    { to: '/admin/team', label: 'المشرفون والصلاحيات', icon: 'key', permission: 'admin.team.manage' },
  ] },
  { id: 'security', title: 'الأمان', icon: 'shield', items: [
    { to: '/admin/security', label: 'الأمان والمراقبة', icon: 'shield', permission: 'admin.security.view' },
  ] },
]

export const LAWYER_NAV: NavGroup[] = [
  { id: 'lawyer', items: [
    { to: '/lawyer', label: 'قائمة المراجعة', icon: 'listChecks', exact: true, also: ['/lawyer/reviews'] },
    { to: '/lawyer/samples', label: 'عينة الاستشهادات', icon: 'badge' },
  ] },
]

const under = (path: string, base: string) => path === base || path.startsWith(`${base}/`)

export function isItemActive(item: NavItem, path: string): boolean {
  if (item.also?.some(p => under(path, p))) return true
  return item.exact ? path === item.to : under(path, item.to)
}

/** The group holding the page on screen; it is opened on its own. */
export function activeGroupId(groups: NavGroup[], path: string): string | undefined {
  return groups.find(g => g.items.some(i => isItemActive(i, path)))?.id
}

/** Keeps the items the permissions open; empty groups drop out. */
export function navForPermissions(groups: NavGroup[], permissions: readonly string[] | undefined): NavGroup[] {
  return groups
    .map(g => ({ ...g, items: g.items.filter(i => hasPermission(permissions, i.permission)) }))
    .filter(g => g.items.length > 0)
}

/**
 * The permission an admin page needs: the one of the sidebar item it belongs to (the longest matching path, so
 * child pages such as /admin/dentists/42 follow their list). Unknown /admin pages need `admin.access` only; the
 * API still checks its own routes.
 */
export function permissionForPath(path: string, groups: NavGroup[] = ADMIN_NAV): AdminPermission | undefined {
  if (!under(path, '/admin')) return undefined
  const item = groups.flatMap(g => g.items)
    .filter(i => i.permission && (i.exact ? path === i.to : under(path, i.to)))
    .sort((a, b) => b.to.length - a.to.length)[0]
  return item?.permission ?? 'admin.access'
}

/** Arabic-friendly match: ignores case, tatweel and the hamza and taa-marbuta spellings. */
function fold(s: string): string {
  return s.toLowerCase().replace(/ـ/g, '').replace(/[أإآ]/g, 'ا').replace(/ة/g, 'ه').replace(/ى/g, 'ي').trim()
}

/** Keeps the items (or whole groups, by title) that match the query; empty groups drop out. */
export function filterNav(groups: NavGroup[], query: string): NavGroup[] {
  const q = fold(query)
  if (!q) return groups
  return groups
    .map(g => (g.title && fold(g.title).includes(q) ? g : { ...g, items: g.items.filter(i => fold(i.label).includes(q)) }))
    .filter(g => g.items.length > 0)
}
