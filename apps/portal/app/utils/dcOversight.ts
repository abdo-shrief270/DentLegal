// Arabic labels and formatting for the Dental Consent oversight pages (docs/dental-consent-api.md §8.6, §9.1, §12.5–12.6).
// An unknown value from the server (a status or event added later) is shown as it comes, never dropped.
import type { DcConsentStatus, DcFileKind } from '~/types/dcOversight'

export const DC_CONSENT_STATUS: Record<DcConsentStatus, { label: string; cls: string; color: string }> = {
  draft: { label: 'مسودة', cls: 'b-gray', color: '#9fb2b8' },
  awaiting_patient_review: { label: 'بانتظار قراءة المريض', cls: 'b-blue', color: '#5b8def' },
  awaiting_signature: { label: 'بانتظار التوقيع', cls: 'b-violet', color: '#8b6cd9' },
  awaiting_doctor_finalization: { label: 'بانتظار اعتماد الطبيب', cls: 'b-amber', color: '#e0a325' },
  signed: { label: 'موقَّع', cls: 'b-green', color: '#16a08a' },
  declined: { label: 'رفض المريض', cls: 'b-red', color: '#d9534f' },
  withdrawn: { label: 'مسحوب', cls: 'b-red', color: '#b5473f' },
  superseded: { label: 'مستبدَل بإقرار مصحَّح', cls: 'b-gray', color: '#6f8790' },
}

export const DC_FILE_KIND: Record<DcFileKind, { label: string; hint: string }> = {
  final_pdf: { label: 'ملفات PDF النهائية', hint: 'نسخة الإقرار الموقَّع، تُحفظ مرة واحدة ولا تُعدَّل.' },
  json_export: { label: 'نسخ البيانات (JSON)', hint: 'نسخة مقروءة آليًا من الإقرار الموقَّع.' },
  exam_sheet: { label: 'أوراق الفحص', hint: 'صورة ورقة الفحص المرفقة بالإقرار.' },
  signature: { label: 'صور التوقيع المؤقتة', hint: 'تُحذف بعد اعتماد الإقرار وإنشاء الـ PDF.' },
  logo: { label: 'شعارات العيادات', hint: 'الشعار الحالي والسابق لكل عيادة.' },
  logo_snapshot: { label: 'نسخ الشعار في الإقرارات', hint: 'الشعار كما ظهر في الإقرار وقت توقيعه.' },
}

export const DC_EVENT_LABELS: Record<string, string> = {
  created: 'إنشاء الإقرار',
  identity_document_checked: 'التحقق من وثيقة الهوية',
  exam_sheet_captured: 'تصوير ورقة الفحص',
  patient_data_confirmed: 'تأكيد بيانات المريض',
  exam_sheet_linked: 'ربط ورقة الفحص',
  patient_selected: 'اختيار المريض',
  ocr_completed: 'اكتمال القراءة الآلية',
  ocr_corrected: 'تصحيح القراءة الآلية',
  template_selected: 'اختيار القالب',
  customised: 'تخصيص النص',
  customization_reset: 'إعادة النص الأصلي',
  proposal_submitted: 'إرسال اقتراح للمكتبة',
  preview_opened: 'معاينة الإقرار',
  presented: 'عرضه على المريض',
  review_completed: 'إتمام القراءة',
  signature_captured: 'التقاط التوقيع',
  consent_confirmed: 'تأكيد الموافقة',
  declined: 'رفض المريض',
  sent_back: 'إعادته للطبيب',
  session_cancelled: 'إلغاء جلسة التوقيع',
  finalized: 'اعتماد الطبيب',
  finalised: 'اعتماد الطبيب',
  pdf_generated: 'إنشاء ملف PDF',
  signature_image_deleted: 'حذف صورة التوقيع المؤقتة',
  pdf_downloaded: 'تنزيل ملف PDF',
  document_retrieved: 'استرجاع المستند',
  withdrawal_created: 'إنشاء طلب سحب',
  addendum_created: 'إنشاء ملحق',
  correction_created: 'إنشاء إقرار مصحَّح',
  withdrawn: 'سحب الموافقة',
  superseded: 'استبداله بإقرار مصحَّح',
  witness_added: 'إضافة شاهد',
  witness_removed: 'حذف شاهد',
}

/** Events worth a colour in the trail; the rest are neutral. */
export function dcEventClass(event: string): string {
  if (['finalized', 'finalised', 'pdf_generated', 'consent_confirmed'].includes(event)) return 'b-green'
  if (['declined', 'withdrawn', 'superseded', 'sent_back', 'session_cancelled'].includes(event)) return 'b-red'
  if (['presented', 'review_completed', 'signature_captured'].includes(event)) return 'b-violet'
  if (event === 'created') return 'b-teal'
  return 'b-gray'
}

/** The acting member's role inside the clinic (`consent_events.actor_role`). */
export const DC_ACTOR_ROLE: Record<string, string> = {
  owner: 'مالك العيادة',
  admin: 'مدير العيادة',
  doctor: 'طبيب',
  staff: 'موظف',
  dentist: 'طبيب',
  system: 'النظام',
}

export const DC_CHAIN_REASON: Record<string, string> = {
  first_event_not_created: 'أول حدث في السلسلة ليس «إنشاء الإقرار».',
  prev_hash_mismatch: 'حدث لا يشير إلى بصمة الحدث الذي قبله: حُذف حدث أو أُدرج في غير موضعه.',
  hash_mismatch: 'بصمة الحدث لا تطابق محتواه: عُدِّل الحدث بعد تسجيله.',
  no_events: 'لا توجد أحداث مسجّلة لهذا الإقرار.',
}

export const dcLabel = (labels: Record<string, string | { label: string }>, value: string): string => {
  const l = labels[value]
  return l === undefined ? value : typeof l === 'string' ? l : l.label
}

const BYTE_UNITS = ['بايت', 'ك.بايت', 'م.بايت', 'ج.بايت', 'ت.بايت']

/** 1536 → «1.5 ك.بايت»: base 1024, one decimal under 10, none above. */
export function formatBytes(bytes: number): string {
  if (!Number.isFinite(bytes) || bytes <= 0) return `0 ${BYTE_UNITS[0]}`
  let unit = 0
  let value = bytes
  while (value >= 1024 && unit < BYTE_UNITS.length - 1) {
    value /= 1024
    unit++
  }
  const shown = unit === 0 || value >= 10 ? Math.round(value).toLocaleString('en-US') : (Math.round(value * 10) / 10).toString()
  return `${shown} ${BYTE_UNITS[unit]}`
}

/** Event metadata as short `key: value` pairs: ids shortened to their first 8 characters, hashes and other long values to 12. */
export function metadataPairs(metadata: Record<string, unknown>): { key: string; value: string }[] {
  const uuid = /^[0-9a-f]{8}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{4}-[0-9a-f]{12}$/i
  const show = (v: unknown): string => {
    if (v === null || v === undefined) return '—'
    if (typeof v === 'string') return uuid.test(v) ? `${v.slice(0, 8)}…` : v.length > 24 ? `${v.slice(0, 12)}…` : v
    if (Array.isArray(v)) return v.map(show).join('، ')
    if (typeof v === 'object') return JSON.stringify(v)
    return String(v)
  }
  return Object.entries(metadata).map(([key, value]) => ({ key, value: show(value) }))
}
