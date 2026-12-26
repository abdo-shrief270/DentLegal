import type { IconName } from '~/utils/icons'

export interface NavItem { to: string; label: string; icon: IconName; exact?: boolean; also?: string[] }
export interface NavGroup { id: string; title?: string; icon?: IconName; items: NavItem[] }

export const ADMIN_NAV: NavGroup[] = [
  { id: 'home', items: [{ to: '/admin', label: 'نظرة عامة', icon: 'grid', exact: true }] },
  { id: 'ops', title: 'التشغيل', icon: 'briefcase', items: [
    { to: '/admin/dentists', label: 'الأطباء', icon: 'users' },
    { to: '/admin/lawyers', label: 'المحامون', icon: 'scale' },
    { to: '/admin/addons', label: 'باقات النقاط', icon: 'layers' },
    { to: '/admin/review-times', label: 'زمن المراجعة', icon: 'hourglass' },
  ] },
  { id: 'content', title: 'المحتوى', icon: 'book', items: [
    { to: '/admin/knowledge', label: 'قاعدة المعرفة', icon: 'database' },
    { to: '/admin/nda', label: 'اتفاقية عدم الإفصاح', icon: 'lock' },
  ] },
  // Dental Consent: the template library of the second app on the platform (DENTAL_CONSENT_PLAN.md §10).
  { id: 'dc', title: 'الإقرارات', icon: 'fileCheck', items: [
    { to: '/admin/dc/overview', label: 'ملخص الإقرارات', icon: 'grid' },
    { to: '/admin/dc/templates', label: 'قوالب الإقرارات', icon: 'fileCheck' },
    { to: '/admin/dc/proposals', label: 'اقتراحات الأطباء', icon: 'pen' },
    { to: '/admin/dc/catalogue', label: 'التخصصات والإجراءات', icon: 'stethoscope' },
    { to: '/admin/dc/import', label: 'استيراد قالب', icon: 'upload' },
    { to: '/admin/dc/clinics', label: 'العيادات', icon: 'building' },
    { to: '/admin/dc/audit', label: 'سجل الإقرارات', icon: 'history' },
    { to: '/admin/dc/settings', label: 'الإعدادات', icon: 'settings' },
  ] },
  { id: 'quality', title: 'الجودة', icon: 'checkCircle', items: [
    { to: '/admin/ratings', label: 'تقييمات الأطباء', icon: 'checkCircle' },
    { to: '/admin/feedback', label: 'الملاحظات', icon: 'chats' },
  ] },
  { id: 'ai', title: 'الذكاء الاصطناعي', icon: 'sparkles', items: [
    { to: '/admin/ai-runs', label: 'سجل AI', icon: 'sparkles' },
    { to: '/admin/ai-costs', label: 'تكاليف AI', icon: 'activity' },
    { to: '/admin/ai-settings', label: 'نماذج AI', icon: 'settings' },
    { to: '/admin/evals', label: 'Evals', icon: 'chart' },
    { to: '/admin/eval-questions', label: 'أسئلة الـ Evals', icon: 'listChecks' },
    { to: '/admin/load-tests', label: 'Load test', icon: 'zap' },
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
