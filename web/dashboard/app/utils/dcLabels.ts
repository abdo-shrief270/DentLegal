// Arabic labels for the Dental Consent template enums (docs/dental-consent-api.md §5–6, DENTAL_CONSENT_PLAN.md §4.2).
import type { DcCondition, DcEditPolicy, DcLayout, DcProposalChange, DcProposalStatus, DcSectionType, DcTemplateKind, DcTemplateStatus, DcVersionStatus } from '~/types/dc'

export const DC_KIND_LABELS: Record<DcTemplateKind, string> = {
  procedure: 'إجراء',
  general: 'نموذج عام',
  ga: 'تخدير عام',
  module: 'وحدة مشتركة',
}

export const DC_TEMPLATE_STATUS: Record<DcTemplateStatus, { label: string; cls: string }> = {
  active: { label: 'نشط', cls: 'b-green' },
  retired: { label: 'متقاعد', cls: 'b-gray' },
}

export const DC_VERSION_STATUS: Record<DcVersionStatus, { label: string; cls: string }> = {
  draft: { label: 'مسودة', cls: 'b-amber' },
  published: { label: 'منشور', cls: 'b-green' },
  archived: { label: 'مؤرشف', cls: 'b-gray' },
}

export const DC_LAYOUT_LABELS: Record<DcLayout, string> = {
  side_by_side: 'العربية والإنجليزية متجاورتان',
  sequential: 'العربية ثم الإنجليزية',
}

export const DC_SECTION_TYPE_LABELS: Record<DcSectionType, string> = {
  description: 'وصف الإجراء',
  objectives: 'الأهداف',
  benefits: 'الفوائد',
  risks: 'المخاطر',
  alternatives: 'البدائل',
  refusal_consequences: 'عواقب الرفض',
  post_care: 'العناية بعد الإجراء',
  local_anaesthesia: 'التخدير الموضعي',
  radiography: 'التصوير الشعاعي',
  patient_questions: 'أسئلة المريض',
  patient_ack: 'إقرار المريض',
  doctor_ack: 'إقرار الطبيب',
  guardian: 'الولي أو الممثل النظامي',
  general: 'عام',
}

export const DC_CONDITION_LABELS: Record<DcCondition, string> = {
  always: 'دائمًا',
  local_anaesthesia: 'عند التخدير الموضعي',
  radiography: 'عند التصوير الشعاعي',
  minor: 'عندما يكون المريض قاصرًا',
}

export const DC_EDIT_POLICY_LABELS: Record<DcEditPolicy, { label: string; hint: string }> = {
  locked: { label: 'مقفل', hint: 'لا يقبل أي تعديل من الطبيب.' },
  editable: { label: 'قابل للتعديل', hint: 'يعدّله الطبيب، ويُسجَّل كل تغيير.' },
  addition_only: { label: 'إضافة فقط', hint: 'يضيف الطبيب نصًا بعده دون تغيير الأصل.' },
  deletion_restricted: { label: 'الحذف بسبب', hint: 'التعديل مسموح، والحذف يتطلب ذكر السبب.' },
}

export const DC_PROPOSAL_STATUS: Record<DcProposalStatus, { label: string; cls: string }> = {
  pending: { label: 'بانتظار القرار', cls: 'b-amber' },
  accepted: { label: 'مقبول', cls: 'b-green' },
  rejected: { label: 'مرفوض', cls: 'b-red' },
}

export const DC_PROPOSAL_CHANGE: Record<DcProposalChange, { label: string; cls: string }> = {
  modified: { label: 'تعديل نص', cls: 'b-blue' },
  added: { label: 'قسم جديد', cls: 'b-teal' },
  removed: { label: 'حذف قسم', cls: 'b-red' },
}

/** `[{ value, label }]` for a Select or SelectButton. */
export function dcOptions<K extends string>(labels: Record<K, string | { label: string }>): { value: K; label: string }[] {
  return (Object.keys(labels) as K[]).map((value) => {
    const l = labels[value]
    return { value, label: typeof l === 'string' ? l : l.label }
  })
}
