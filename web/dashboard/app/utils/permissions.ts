// Admin roles and permissions in the portal (docs/admin-guide-ar.md «المشرفون والصلاحيات»). The backend decides
// (AdminAccess::MATRIX) and enforces on every route; the dashboard only hides what the session's permissions don't
// open. ROLE_PERMISSIONS mirrors the backend for the mock API and the labels.
import type { AdminPermission, AdminRole } from '~/types/api'

export const ADMIN_ROLES: AdminRole[] = ['super_admin', 'content_admin', 'support_admin', 'finance_admin', 'auditor']

export const ADMIN_ROLE_LABELS: Record<AdminRole, string> = {
  super_admin: 'مشرف عام',
  content_admin: 'مشرف المحتوى',
  support_admin: 'مشرف الدعم',
  finance_admin: 'مشرف المالية',
  auditor: 'مدقق (قراءة فقط)',
}

export const ADMIN_PERMISSION_LABELS: Record<AdminPermission, string> = {
  'admin.access': 'دخول لوحة الإدارة والنظرة العامة',
  'admin.team.manage': 'إدارة المشرفين والصلاحيات',
  'admin.settings.manage': 'إعدادات النظام ونماذج AI والـ Evals',
  'admin.security.view': 'عرض أحداث الأمان',
  'admin.audit.view': 'عرض سجلات التدقيق',
  'admin.ai_log.view': 'عرض سجل AI',
  'admin.knowledge.manage': 'إدارة قاعدة المعرفة',
  'admin.consent_library.manage': 'إدارة مكتبة الإقرارات وقوالبها',
  'admin.nda.manage': 'إدارة اتفاقية عدم الإفصاح',
  'admin.accounts.view': 'عرض حسابات الأطباء والمحامين',
  'admin.accounts.manage': 'دعوة وتعديل وإيقاف حسابات الأطباء والمحامين',
  'admin.clinics.view': 'عرض ملخص الإقرارات والعيادات',
  'admin.clinics.manage': 'تعديل العيادات',
  'admin.feedback.view': 'عرض التقييمات والملاحظات وزمن المراجعة',
  'admin.feedback.manage': 'تحديث حالة الملاحظات',
  'admin.credits.view': 'عرض النقاط والباقات',
  'admin.credits.manage': 'إدارة الرصيد والباقات',
  'admin.ai_spend.view': 'عرض تكاليف AI',
  'admin.ai_spend.manage': 'تعديل حد إنفاق AI',
}

export const ALL_ADMIN_PERMISSIONS = Object.keys(ADMIN_PERMISSION_LABELS) as AdminPermission[]

export const ROLE_PERMISSIONS: Record<AdminRole, AdminPermission[]> = {
  super_admin: ALL_ADMIN_PERMISSIONS,
  content_admin: ['admin.access', 'admin.knowledge.manage', 'admin.consent_library.manage', 'admin.nda.manage'],
  support_admin: [
    'admin.access', 'admin.accounts.view', 'admin.accounts.manage', 'admin.clinics.view', 'admin.clinics.manage',
    'admin.feedback.view', 'admin.feedback.manage', 'admin.credits.view',
  ],
  finance_admin: ['admin.access', 'admin.accounts.view', 'admin.credits.view', 'admin.credits.manage', 'admin.ai_spend.view', 'admin.ai_spend.manage'],
  auditor: [
    'admin.access', 'admin.audit.view', 'admin.ai_log.view', 'admin.security.view', 'admin.clinics.view',
    'admin.feedback.view', 'admin.credits.view', 'admin.ai_spend.view',
  ],
}

export function hasPermission(granted: readonly string[] | undefined, permission: AdminPermission | undefined): boolean {
  return permission === undefined || (granted ?? []).includes(permission)
}
