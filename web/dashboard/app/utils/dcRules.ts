// Client-side checks for the Dental Consent template editor. They mirror the server's rules (DENTAL_CONSENT_PLAN.md
// §6.2 and §6.6) so the admin sees problems while typing; the server stays the authority. Warnings never block saving;
// the field validators below block their form.
import type { DcPublishInput, DcSection, DcTemplateInput } from '~/types/dc'
import { DC_PLACEHOLDERS, parseDcBody } from './dcBody'

export type DcLang = 'ar' | 'en'
export interface DcWarning { code: string; message: string; lang: DcLang | null }

const DIGIT = '[0-9٠-٩]'
const NUMBER = `${DIGIT}+(?:[.,٫]${DIGIT}+)?`

/** Percentages and numeric risk rates. The drafts state risks qualitatively (§6.6): no statistics. */
const RATE_PATTERNS: RegExp[] = [
  /[%٪]/,
  new RegExp(`${NUMBER}\\s*(?:في\\s*ال?ما?ئة|بالما?ئة|percent|per\\s*cent)`, 'i'),
  new RegExp(`${NUMBER}\\s*(?:in|out\\s+of|of\\s+every)\\s+${NUMBER}`, 'i'),
  new RegExp(`${NUMBER}\\s*(?:من\\s*كل|من\\s*أصل|من)\\s*${NUMBER}`),
  new RegExp(`(?:نسبة|معدل|احتمال)\\S*\\s+(?:حوالي\\s+|نحو\\s+)?${NUMBER}`),
  new RegExp(`\\b(?:rate|risk|chance|incidence|likelihood)\\s+(?:of\\s+)?(?:about\\s+|around\\s+|approximately\\s+)?${NUMBER}`, 'i'),
]

const LA_TEXT: Record<DcLang, RegExp> = {
  ar: /(?:ال)?تخدير\s+(?:ال)?موضعي|(?:ال)?مخدر\s+(?:ال)?موضعي|(?:ال)?بنج\s+(?:ال)?موضعي/,
  en: /\blocal\s+an(?:a)?esthe|\blidocaine\b|\barticaine\b|\bmepivacaine\b|\bnerve\s+block\b/i,
}
const RADIOGRAPHY_TEXT: Record<DcLang, RegExp> = {
  ar: /(?:ال)?أشع[ةه]|(?:ال)?تصوير\s+(?:ال)?شعاعي|بانورام/,
  en: /\bx-?rays?\b|\bradiograph|\bradiolog|\bcbct\b|\bcone[- ]beam\b|\bpanoramic\b|\bioni[sz]ing\b|\bradiation\b/i,
}

const LANG_NAME: Record<DcLang, string> = { ar: 'العربي', en: 'الإنجليزي' }

export function hasRiskRate(text: string): boolean {
  return RATE_PATTERNS.some((re) => re.test(text))
}

export function mentionsLocalAnaesthesia(text: string, lang: DcLang): boolean {
  return LA_TEXT[lang].test(text)
}

export function mentionsRadiography(text: string, lang: DcLang): boolean {
  return RADIOGRAPHY_TEXT[lang].test(text)
}

/** Warnings for one section, in both languages. */
export function sectionWarnings(section: Pick<DcSection, 'sectionType' | 'condition' | 'bodyAr' | 'bodyEn' | 'dedupeKey'>): DcWarning[] {
  const out: DcWarning[] = []
  const bodies: Record<DcLang, string> = { ar: section.bodyAr ?? '', en: section.bodyEn ?? '' }
  const placeholders: Partial<Record<DcLang, string[]>> = {}

  for (const lang of ['ar', 'en'] as const) {
    const text = bodies[lang]
    if (!text.trim()) {
      out.push({ code: 'missing_language', message: `النص ${LANG_NAME[lang]} فارغ. كل قسم يحتاج اللغتين.`, lang })
      continue
    }
    if (hasRiskRate(text)) {
      out.push({ code: 'risk_rate', message: `النص ${LANG_NAME[lang]} فيه نسبة مئوية أو معدل رقمي. تُذكر المخاطر وصفيًا دون إحصاءات.`, lang })
    }
    if (section.condition !== 'local_anaesthesia' && mentionsLocalAnaesthesia(text, lang)) {
      out.push({ code: 'la_outside_condition', message: `النص ${LANG_NAME[lang]} يذكر التخدير الموضعي في قسم شرطه ليس «عند التخدير الموضعي». انقل هذا النص إلى قسم بهذا الشرط.`, lang })
    }
    if (section.condition !== 'radiography' && mentionsRadiography(text, lang)) {
      out.push({ code: 'radiography_outside_condition', message: `النص ${LANG_NAME[lang]} يذكر الأشعة في قسم شرطه ليس «عند التصوير الشعاعي». انقل هذا النص إلى قسم بهذا الشرط.`, lang })
    }
    const parsed = parseDcBody(text)
    placeholders[lang] = parsed.placeholders
    if (parsed.unknownPlaceholders.length) {
      out.push({ code: 'unknown_placeholder', message: `حقل غير معروف في النص ${LANG_NAME[lang]}: ${parsed.unknownPlaceholders.map((p) => `{{${p}}}`).join('، ')}. المتاح: ${DC_PLACEHOLDERS.map((p) => `{{${p}}}`).join('، ')}.`, lang })
    }
    if (parsed.unbalancedBoldLines.length) {
      out.push({ code: 'unbalanced_bold', message: `علامة ** غير مغلقة في النص ${LANG_NAME[lang]} (السطر ${parsed.unbalancedBoldLines.join('، ')}).`, lang })
    }
  }

  if (section.sectionType === 'local_anaesthesia' && section.condition !== 'local_anaesthesia') {
    out.push({ code: 'la_type_condition', message: 'قسم من نوع «التخدير الموضعي» يجب أن يكون شرطه «عند التخدير الموضعي».', lang: null })
  }
  if (section.sectionType === 'radiography' && section.condition !== 'radiography') {
    out.push({ code: 'radiography_type_condition', message: 'قسم من نوع «التصوير الشعاعي» يجب أن يكون شرطه «عند التصوير الشعاعي».', lang: null })
  }
  if (placeholders.ar && placeholders.en) {
    const a = [...placeholders.ar].sort().join(','), e = [...placeholders.en].sort().join(',')
    if (a !== e) out.push({ code: 'placeholder_mismatch', message: 'الحقول ({{…}}) في النص العربي لا تطابق الحقول في النص الإنجليزي.', lang: null })
  }
  if (section.dedupeKey && !/^[a-z0-9][a-z0-9_.-]*$/.test(section.dedupeKey)) {
    out.push({ code: 'dedupe_key_format', message: 'مفتاح عدم التكرار بأحرف إنجليزية صغيرة وأرقام و _ . - فقط.', lang: null })
  }
  return out
}

/** Warnings across the whole version: no sections, a dedupe key used twice. */
export function versionWarnings(sections: Pick<DcSection, 'dedupeKey'>[]): DcWarning[] {
  const out: DcWarning[] = []
  if (!sections.length) out.push({ code: 'no_sections', message: 'الإصدار بلا أقسام.', lang: null })
  const seen = new Map<string, number>()
  for (const s of sections) if (s.dedupeKey) seen.set(s.dedupeKey, (seen.get(s.dedupeKey) ?? 0) + 1)
  for (const [key, n] of seen) {
    if (n > 1) out.push({ code: 'duplicate_dedupe_key', message: `مفتاح عدم التكرار «${key}» مستخدم في ${n} أقسام من الإصدار نفسه.`, lang: null })
  }
  return out
}

// ---------- form validators (field → Arabic message; empty object = valid) ----------

export type DcFieldErrors<K extends string> = Partial<Record<K, string>>

export const DC_CODE_PATTERN = /^[A-Z][A-Z0-9]*(?:-[A-Z0-9]+)*$/

/** A module is never selectable, and only a procedure template points at a procedure. */
export function normalizeTemplateInput(input: DcTemplateInput): DcTemplateInput {
  return {
    ...input,
    code: input.code.trim().toUpperCase(),
    titleAr: input.titleAr.trim(),
    titleEn: input.titleEn.trim(),
    procedureId: input.kind === 'procedure' ? input.procedureId : null,
    selectable: input.kind === 'module' ? false : input.selectable,
  }
}

export function validateTemplateInput(raw: DcTemplateInput): DcFieldErrors<keyof DcTemplateInput> {
  const input = normalizeTemplateInput(raw)
  const errors: DcFieldErrors<keyof DcTemplateInput> = {}
  if (!input.code) errors.code = 'الرمز مطلوب.'
  else if (!DC_CODE_PATTERN.test(input.code) || input.code.length > 40) errors.code = 'الرمز بأحرف إنجليزية كبيرة وأرقام تفصلها شرطات، مثل ENDO-RCT.'
  if (!input.titleAr) errors.titleAr = 'العنوان العربي مطلوب.'
  if (!input.titleEn) errors.titleEn = 'العنوان الإنجليزي مطلوب.'
  if (input.kind === 'procedure') {
    if (!input.specialtyId) errors.specialtyId = 'اختر التخصص.'
    if (!input.procedureId) errors.procedureId = 'اختر الإجراء.'
  }
  return errors
}

export function validateCatalogueEntry(input: { code: string; nameAr: string; nameEn: string }): DcFieldErrors<'code' | 'nameAr' | 'nameEn'> {
  const errors: DcFieldErrors<'code' | 'nameAr' | 'nameEn'> = {}
  const code = input.code.trim().toUpperCase()
  if (!code) errors.code = 'الرمز مطلوب.'
  else if (!DC_CODE_PATTERN.test(code) || code.length > 40) errors.code = 'الرمز بأحرف إنجليزية كبيرة وأرقام تفصلها شرطات.'
  if (!input.nameAr.trim()) errors.nameAr = 'الاسم العربي مطلوب.'
  if (!input.nameEn.trim()) errors.nameEn = 'الاسم الإنجليزي مطلوب.'
  return errors
}

/** Both reviewer names and the approval date are required; the date can't be in the future. `today` is YYYY-MM-DD. */
export function validatePublish(input: DcPublishInput, today: string): DcFieldErrors<keyof DcPublishInput> {
  const errors: DcFieldErrors<keyof DcPublishInput> = {}
  if (input.clinicalReviewer.trim().length < 3) errors.clinicalReviewer = 'اكتب اسم المراجع السريري.'
  if (input.legalReviewer.trim().length < 3) errors.legalReviewer = 'اكتب اسم المراجع القانوني.'
  if (!/^\d{4}-\d{2}-\d{2}$/.test(input.approvedOn) || Number.isNaN(Date.parse(input.approvedOn))) errors.approvedOn = 'اختر تاريخ الاعتماد.'
  else if (input.approvedOn > today) errors.approvedOn = 'تاريخ الاعتماد لا يكون في المستقبل.'
  return errors
}

/** YYYY-MM-DD of a local date (a DatePicker value), without the UTC shift of toISOString. */
export function localIsoDate(date: Date): string {
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`
}
