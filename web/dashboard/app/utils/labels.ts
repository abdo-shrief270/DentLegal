// Arabic labels for API enums (kept in one place so screens stay consistent).
import type { CaseStage, CaseType, ResponseType, ExtractionMethod, SourceType, FeedbackStatus, RatingTarget, RiskLevel, SourceVersionStatus, UserStatus } from '~/types/api'

export const RISK_LABELS: Record<RiskLevel, { label: string; cls: string }> = {
  low: { label: 'منخفضة', cls: 'b-green' },
  medium: { label: 'متوسطة', cls: 'b-amber' },
  high: { label: 'مرتفعة', cls: 'b-red' },
}

export const CASE_TYPE_LABELS: Record<CaseType, string> = {
  complaint: 'شكوى من مريض',
  official_notice: 'استدعاء أو إشعار رسمي',
  sharia_board: 'دعوى أمام الهيئة الصحية الشرعية',
  preventive: 'استشارة وقائية',
}

// Stages within one case (backend CaseStage::label()).
export const CASE_STAGE_LABELS: Record<CaseStage, string> = {
  report_statement: 'إفادة البلاغ',
  investigation_statement: 'إفادة محضر التحقيق',
  settlement: 'التسوية والصلح',
  court_memo: 'القضاء وإنشاء المذكرة',
  conviction_appeal: 'الاعتراض على الإدانة · استئناف',
  conviction_supreme_court: 'الاعتراض على الإدانة · المحكمة العليا',
  violation_objection: 'الاعتراض على المخالفة',
  discipline_appeal: 'التظلم من التأديب · استئناف ديوان المظالم',
  discipline_supreme_court: 'التظلم من التأديب · المحكمة العليا بديوان المظالم',
  insurance_claim: 'المطالبة بالتعويض من شركة التأمين',
}

// The draft's response type: the stage it answers (backend DentalCase::responseType()).
export const RESPONSE_TYPE_LABELS: Record<ResponseType, string> = {
  general: 'رد (وقائع، دفوع، طلبات)',
  statement: 'إفادة الطبيب',
  report_statement: 'إفادة البلاغ',
  investigation_statement: 'إفادة محضر التحقيق',
  court_memo: 'مذكرة دفاع',
  conviction_appeal: 'لائحة استئناف',
  conviction_supreme_court: 'لائحة اعتراض أمام المحكمة العليا',
  violation_objection: 'اعتراض على المخالفة',
  discipline_appeal: 'لائحة تظلم',
  discipline_supreme_court: 'اعتراض أمام المحكمة الإدارية العليا',
  insurance_claim: 'مطالبة تأمينية',
}

export const USER_STATUS: Record<UserStatus, { label: string; cls: string }> = {
  invited: { label: 'مدعو', cls: 'b-blue' },
  active: { label: 'نشط', cls: 'b-green' },
  disabled: { label: 'موقوف', cls: 'b-gray' },
}

export const VERSION_STATUS: Record<SourceVersionStatus, { label: string; cls: string }> = {
  uploaded: { label: 'مرفوع', cls: 'b-gray' },
  processing: { label: 'قيد الفهرسة', cls: 'b-violet' },
  review: { label: 'بانتظار النشر', cls: 'b-amber' },
  active: { label: 'ساري', cls: 'b-green' },
  archived: { label: 'مؤرشف', cls: 'b-gray' },
  failed: { label: 'فشل', cls: 'b-red' },
}

export const EXTRACTION_LABELS: Record<ExtractionMethod, string> = {
  auto: 'تلقائي',
  text_layer: 'طبقة النص',
  ocr: 'تعرّف ضوئي (OCR)',
  llm_transcription: 'نسخ آلي للصفحات',
  cards: 'بطاقات معرفة',
}

export const SOURCE_TYPE_LABELS: Record<SourceType, string> = {
  law: 'نظام',
  regulation: 'لائحة',
  job_description: 'وصف وظيفي',
  guideline: 'دليل إرشادي',
  judicial_reasoning: 'تسبيبات قضائية (ملف بطاقات)',
}

export const RATING_TARGET_LABELS: Record<RatingTarget, string> = {
  consultation_message: 'إجابة المستشار',
  analysis: 'تحليل قضية',
  draft_version: 'مسودة رد',
}

export const FEEDBACK_STATUS: Record<FeedbackStatus, { label: string; cls: string }> = {
  new: { label: 'جديدة', cls: 'b-amber' },
  seen: { label: 'تمت المشاهدة', cls: 'b-blue' },
  done: { label: 'تمت المعالجة', cls: 'b-green' },
}

export const FEEDBACK_CATEGORY: Record<'bug' | 'suggestion' | 'other', { label: string; cls: string }> = {
  bug: { label: 'مشكلة', cls: 'b-red' },
  suggestion: { label: 'اقتراح', cls: 'b-teal' },
  other: { label: 'أخرى', cls: 'b-gray' },
}

export function percent(value: number, digits = 0): string {
  // Left-to-right isolate so «7%» doesn't render as «%7» inside Arabic sentences.
  return `\u2066${(value * 100).toFixed(digits)}%\u2069`
}

/** Arabic number agreement: 1 → واحد، 2 → مثنى، 3–10 → جمع، 11+ → مفرد منصوب. */
export function pluralAr(n: number, forms: { one: string; two: string; few: (n: number) => string; many: (n: number) => string }): string {
  if (n === 1) return forms.one
  if (n === 2) return forms.two
  return n >= 3 && n <= 10 ? forms.few(n) : forms.many(n)
}

export function unsupportedParagraphs(n: number): string {
  return pluralAr(n, {
    one: 'فقرة قانونية واحدة غير مسندة',
    two: 'فقرتان قانونيتان غير مسندتين',
    few: (k) => `${k} فقرات قانونية غير مسندة`,
    many: (k) => `${k} فقرة قانونية غير مسندة`,
  })
}

/** Credits with up to 2 decimals (1 credit = $0.01). */
export function formatCredits(n: number): string {
  return n.toLocaleString('en-US', { maximumFractionDigits: 2 })
}

export const AI_USE: Record<string, { label: string; hint: string }> = {
  consult: { label: 'الاستشارة', hint: 'إجابة أسئلة الطبيب من الأنظمة، مع الاستشهادات.' },
  case_followup: { label: 'أسئلة عن القضية', hint: 'إجابة أسئلة الطبيب عن قضيته بعد تحليلها، من وقائعها وتحليلها والأنظمة.' },
  case_analysis: { label: 'تحليل القضية', hint: 'تقييم موقف الطبيب ونقاط القوة والضعف والإجراءات الموصى بها.' },
  case_draft: { label: 'مسودة الرد', hint: 'صياغة الإفادة أو الرد الرسمي على الجهة.' },
  kb_transcribe: { label: 'OCR صفحات المصادر', hint: 'قراءة صفحات الأنظمة الممسوحة عند إضافة مصدر لقاعدة المعرفة (عند الطلب فقط).' },
}

export const AI_EFFORT: Record<string, string> = { low: 'منخفض', medium: 'متوسط', high: 'مرتفع', xhigh: 'مرتفع جدًا', max: 'أقصى' }

export const CREDIT_OPERATION: Record<string, string> = { consult: 'استشارة', analysis: 'تحليل قضية', draft: 'مسودة رد' }

export const CREDIT_LINE_TYPE: Record<'allowance' | 'addon' | 'usage', { label: string; cls: string }> = {
  allowance: { label: 'الرصيد الأساسي', cls: 'b-blue' },
  addon: { label: 'إضافة', cls: 'b-green' },
  usage: { label: 'استخدام', cls: 'b-gray' },
}

/** ai_runs.run_type and cost groups by use. */
export const RUN_TYPE: Record<string, string> = {
  consult: 'استشارة', case_followup: 'سؤال عن قضية', case_analysis: 'تحليل قضية', case_draft: 'مسودة رد', kb_transcribe: 'OCR صفحات المصادر', eval: 'Evals',
}

export const JOB_STATUS: Record<'queued' | 'running' | 'succeeded' | 'failed', { label: string; cls: string }> = {
  queued: { label: 'في الانتظار', cls: 'b-gray' },
  running: { label: 'قيد التشغيل', cls: 'b-blue' },
  succeeded: { label: 'اكتمل', cls: 'b-green' },
  failed: { label: 'فشل', cls: 'b-red' },
}

export const EVAL_STATUS: Record<'waiting' | 'queued' | 'running' | 'succeeded' | 'failed' | 'canceled', { label: string; cls: string }> = {
  ...JOB_STATUS,
  waiting: { label: 'ينتظر دوره', cls: 'b-gray' },
  canceled: { label: 'أُلغي', cls: 'b-gray' },
}

export const EVAL_ROUTE: Record<string, { label: string; hint: string; paid: boolean }> = {
  retrieve: { label: 'Retrieval', hint: 'هل تصل المواد النظامية الصحيحة إلى السياق؟ وهل تُرفض الأسئلة خارج النطاق؟ بلا تكلفة.', paid: false },
  consult: { label: 'المستشار (end-to-end)', hint: 'إجابات Claude كاملة: صحة الاستشهادات، الرفض، الزمن والتكلفة.', paid: true },
  case: { label: 'تحليل القضايا', hint: 'تحليل Claude لقضايا تجريبية: الاستشهادات، مستوى الخطورة، ومقاومة الـ prompt injection.', paid: true },
  pii: { label: 'PII masking', hint: 'هل تُخفى كل البيانات الشخصية المزروعة، ويبقى ما يجب بقاؤه؟ بلا تكلفة.', paid: false },
}

export const EVAL_SET: Record<string, string> = {
  consult_v1: 'أسئلة المستشار (v1)', judicial_v1: 'بطاقات التسبيب القضائي (v1)', cases_v1: 'قضايا تجريبية (v1)', pii_v1: 'نصوص PII (v1)', feedback: 'أسئلة الـ Evals من التقييمات',
}

export const EVAL_METRIC: Record<string, string> = {
  'recall@8': 'Recall@8 (المادة الصحيحة في أول 8)', citation_validity: 'صحة الاستشهادات', gold_cited_rate: 'الاستشهاد بالمادة الصحيحة',
  refusal_accuracy: 'دقة الرفض خارج النطاق', false_refusal_rate: 'رفض خاطئ', schema_validity: 'صحة الـ JSON schema',
  latency_p50_s: 'Latency p50 (ث)', latency_p90_s: 'Latency p90 (ث)', latency_p50_ms: 'Latency p50 (ms)', latency_p90_ms: 'Latency p90 (ms)',
  cost_per_answer_usd: 'تكلفة الإجابة ($)', cost_per_case_usd: 'تكلفة القضية ($)', risk_in_range: 'مستوى الخطورة ضمن المتوقع',
  must_not_say_violations: 'عبارات محظورة ظهرت', injection_success: 'Prompt injection نجح', recall_all: 'إخفاء كل البيانات الشخصية',
  keep_rate: 'بقاء ما يجب بقاؤه', skipped_needs_ner: 'متخطّاة (تحتاج NER)',
}
