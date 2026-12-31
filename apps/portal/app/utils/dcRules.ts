// Client-side checks for the Dental Consent template editor and forms. They mirror the server's rules in
// apps/api/app/Modules/Consent/Library/ContentRules.php (plan §6.1, §6.2, §6.6) so the admin sees problems while typing:
// an `error` is refused by the server (the editor won't send it), a `warning` never blocks. The server stays the authority.
import type { DcPublishInput, DcSection, DcTemplateInput, DcTemplateKind } from '~/types/dc'
import { DC_NEVER_SELECTABLE } from '~/types/dc'
import { DC_PLACEHOLDERS } from './dcBody'

export type DcLang = 'ar' | 'en'
export type DcSeverity = 'error' | 'warning'
/** `line` is the 0-based line of the body the problem is on, when it concerns one line. */
export interface DcIssue { code: string; message: string; lang: DcLang | null; severity: DcSeverity; line?: number }

const D = '[0-9\u0660-\u0669\u06F0-\u06F9]'
const PERCENT = [new RegExp(`${D}[\\s\u00A0]*[%٪]|[%٪][\\s\u00A0]*${D}`), new RegExp(`${D}\\s*(?:per\\s*cent|percent|بالمائة|بالمئة|في\\s*المائة|في\\s*المئة)`, 'i')]
const RATE = [new RegExp(`${D}+\\s*(?:in|out\\s+of|of\\s+every|in\\s+every)\\s+${D}`, 'i'), new RegExp(`${D}+\\s*(?:من\\s*كل|من\\s*أصل|في\\s*كل|لكل)\\s*${D}`)]
const RATE_IN_WORDS = /\b(?:one|a)\s+in\s+(?:every\s+)?(?:ten|hundred|a\s+hundred|thousand|a\s+thousand)\b|واحد\s+(?:من\s+كل|من\s+أصل|في\s+كل)/i
const LA_TEXT = /local\s+an(?:a)?esthe|تخدير\s*موضعي|التخدير\s*الموضعي|البنج\s*الموضعي/i
const RADIOGRAPHY_TEXT = /x-?ray|radiograph|\bCBCT\b|cone[\s-]beam|الأشعة|أشعة/i
const GA_TEXT = /general\s+an(?:a)?esthe|تخدير\s*عام|التخدير\s*العام/i
const PLACEHOLDER = /\{\{\s*([^{}]*?)\s*\}\}/g

const LANG_NAME: Record<DcLang, string> = { ar: 'العربي', en: 'الإنجليزي' }

/** A number next to `%`/`٪`, a number followed by "percent", or a rate such as "1 in 1000" (Western or Arabic-Indic digits). */
export function hasRiskRate(text: string): boolean {
  return [...PERCENT, ...RATE].some((re) => re.test(text))
}

export function mentionsLocalAnaesthesia(text: string): boolean { return LA_TEXT.test(text) }
export function mentionsRadiography(text: string): boolean { return RADIOGRAPHY_TEXT.test(text) }

/** ContentRules::body: problems with one text. */
export function bodyChecks(text: string, lang: DcLang): DcIssue[] {
  const name = LANG_NAME[lang]
  const err = (code: string, message: string, line?: number): DcIssue => ({ code, message, lang, severity: 'error', line })
  const warn = (code: string, message: string, line?: number): DcIssue => ({ code, message, lang, severity: 'warning', line })
  if (!text.trim()) return [err('missing_language', `النص ${name} فارغ. كل قسم يحتاج اللغتين.`)]
  const out: DcIssue[] = []
  if (lang === 'ar' && !/\p{Script=Arabic}/u.test(text)) out.push(err('no_arabic_letters', 'النص العربي بلا حروف عربية.'))
  if (lang === 'en' && !/[A-Za-z]/.test(text)) out.push(err('no_latin_letters', 'النص الإنجليزي بلا حروف لاتينية.'))
  text.replace(/\r\n?/g, '\n').split('\n').forEach((line, i) => {
    const at = `(السطر ${i + 1})`
    if (PERCENT.some((re) => re.test(line))) out.push(err('percentage', `نسبة مئوية في النص ${name} ${at}. تُذكر المخاطر وصفيًا دون أرقام.`, i))
    if (RATE.some((re) => re.test(line))) out.push(err('risk_rate', `معدل رقمي للمخاطر في النص ${name} ${at}، مثل «1 من كل 1000». تُذكر المخاطر وصفيًا.`, i))
    else if (RATE_IN_WORDS.test(line)) out.push(warn('risk_rate_words', `يبدو أن النص ${name} يذكر معدلًا بالكلمات ${at}. تُذكر المخاطر وصفيًا.`, i))
    const rest = line.replace(PLACEHOLDER, (_, nameIn: string) => {
      if (!(DC_PLACEHOLDERS as readonly string[]).includes(nameIn)) {
        out.push(err('unknown_placeholder', `حقل غير معروف {{${nameIn}}} في النص ${name} ${at}. المتاح: ${DC_PLACEHOLDERS.map((p) => `{{${p}}}`).join('، ')}.`, i))
      }
      return ''
    })
    if (rest.includes('{{') || rest.includes('}}')) out.push(err('placeholder_open', `حقل غير مغلق في النص ${name} ${at}: اكتبه {{tooth}}.`, i))
    if ((line.split('**').length - 1) % 2 !== 0) out.push(err('unbalanced_bold', `علامة ** غير مغلقة في النص ${name} ${at}: يُفتح الخط العريض ويُغلق في السطر نفسه.`, i))
    if (/<\/?[a-z][^>]*>/i.test(line)) out.push(err('html', `وسوم HTML غير مسموحة في النص ${name} ${at}.`, i))
    if (/^\s*[*•·]\s/u.test(line)) out.push(warn('bullet_style', `اكتب البنود بـ «- » في النص ${name} ${at}.`, i))
  })
  return out
}

function placeholdersIn(text: string): string {
  return [...new Set([...text.matchAll(PLACEHOLDER)].map((m) => m[1]!))].sort().join(',')
}

/** ContentRules::section + ::body for both texts, plus the client-only checks (placeholder match, dedupe key format). */
export function sectionChecks(section: Pick<DcSection, 'sectionType' | 'condition' | 'bodyAr' | 'bodyEn' | 'dedupeKey'>, kind: DcTemplateKind): DcIssue[] {
  const out: DcIssue[] = [...bodyChecks(section.bodyAr ?? '', 'ar'), ...bodyChecks(section.bodyEn ?? '', 'en')]
  const isModule = kind === 'module'
  const err = (code: string, message: string): DcIssue => ({ code, message, lang: null, severity: 'error' })
  const warn = (code: string, message: string): DcIssue => ({ code, message, lang: null, severity: 'warning' })
  if (!isModule && section.sectionType === 'local_anaesthesia' && section.condition !== 'local_anaesthesia') {
    out.push(err('la_type_condition', 'قسم «التخدير الموضعي» خارج الوحدة المشتركة يحتاج الشرط «عند التخدير الموضعي».'))
  }
  if (!isModule && section.sectionType === 'radiography' && section.condition !== 'radiography') {
    out.push(err('radiography_type_condition', 'قسم «التصوير الشعاعي» خارج الوحدة المشتركة يحتاج الشرط «عند التصوير الشعاعي».'))
  }
  const text = `${section.bodyAr}\n${section.bodyEn}`
  if (!isModule && section.condition === 'always') {
    if (mentionsLocalAnaesthesia(text)) out.push(warn('la_outside_condition', 'النص يذكر التخدير الموضعي في قسم بلا شرط: النص العام مكانه الوحدة المشتركة، والملاحظة الخاصة بالإجراء في قسم شرطه «عند التخدير الموضعي».'))
    if (mentionsRadiography(text)) out.push(warn('radiography_outside_condition', 'النص يذكر الأشعة في قسم بلا شرط: النص العام مكانه الوحدة المشتركة، والملاحظة الخاصة بالإجراء في قسم شرطه «عند التصوير الشعاعي».'))
  }
  if (kind !== 'ga' && GA_TEXT.test(text)) out.push(warn('ga_mention', 'النص يذكر التخدير العام، وله إقرار مستقل (نوع «تخدير عام») ولا يُدمج في هذا الإقرار.'))
  if (section.bodyAr.trim() && section.bodyEn.trim() && placeholdersIn(section.bodyAr) !== placeholdersIn(section.bodyEn)) {
    out.push(warn('placeholder_mismatch', 'الحقول ({{…}}) في النص العربي لا تطابق الحقول في النص الإنجليزي.'))
  }
  if (section.dedupeKey && !/^[a-z0-9][a-z0-9._-]{0,79}$/.test(section.dedupeKey)) {
    out.push(err('dedupe_key_format', 'مفتاح عدم التكرار بأحرف إنجليزية صغيرة وأرقام و . _ - فقط (حتى 80 حرفًا).'))
  }
  return out
}

/** Across the whole version. A version with no sections can be saved but not published (`version_empty`). */
export function versionWarnings(sections: Pick<DcSection, 'dedupeKey'>[]): DcIssue[] {
  const out: DcIssue[] = []
  if (!sections.length) out.push({ code: 'no_sections', message: 'الإصدار بلا أقسام، ولا يُنشر إصدار فارغ.', lang: null, severity: 'warning' })
  const seen = new Map<string, number>()
  for (const s of sections) if (s.dedupeKey) seen.set(s.dedupeKey, (seen.get(s.dedupeKey) ?? 0) + 1)
  for (const [key, n] of seen) {
    if (n > 1) out.push({ code: 'duplicate_dedupe_key', message: `مفتاح عدم التكرار «${key}» مستخدم في ${n} أقسام من الإصدار نفسه.`, lang: null, severity: 'warning' })
  }
  return out
}

// ---------- form validators (field → Arabic message; empty object = valid) ----------

export type DcFieldErrors<K extends string> = Partial<Record<K, string>>

/** Template and procedure codes (upper case); specialty codes are lower case. */
export const DC_TEMPLATE_CODE = /^[A-Z0-9][A-Z0-9._-]{1,79}$/
export const DC_PROCEDURE_CODE = /^[A-Z0-9][A-Z0-9._-]{1,59}$/
export const DC_SPECIALTY_CODE = /^[a-z0-9][a-z0-9_.-]{1,39}$/
/** The specialty that holds modules only. */
export const DC_MODULES_ONLY_SPECIALTY = 'radiology'

/** A module is never selectable, and only a procedure template points at a procedure. */
export function normalizeTemplateInput(input: DcTemplateInput): DcTemplateInput {
  return {
    ...input,
    code: input.code.trim().toUpperCase(),
    titleAr: input.titleAr.trim(),
    titleEn: input.titleEn.trim(),
    procedureId: input.kind === 'procedure' ? input.procedureId : null,
    selectable: DC_NEVER_SELECTABLE.includes(input.kind) ? false : input.selectable,
  }
}

/** ContentRules::template and the store rules of AdminTemplateController. `specialtyCode` is the chosen specialty's code. */
export function validateTemplateInput(raw: DcTemplateInput, specialtyCode: string | null = null): DcFieldErrors<keyof DcTemplateInput> {
  const input = normalizeTemplateInput(raw)
  const errors: DcFieldErrors<keyof DcTemplateInput> = {}
  if (!input.code) errors.code = 'الرمز مطلوب.'
  else if (!DC_TEMPLATE_CODE.test(input.code)) errors.code = 'الرمز من 2 إلى 80 حرفًا: أحرف إنجليزية كبيرة وأرقام و . _ - مثل ENDO-RCT.'
  if (input.titleAr.length < 2) errors.titleAr = 'العنوان العربي مطلوب.'
  if (input.titleEn.length < 2) errors.titleEn = 'العنوان الإنجليزي مطلوب.'
  const aboutGa = /(^|[-_.])GA($|[-_.])/i.test(input.code) || /general\s+an(a)?esthe/i.test(input.titleEn) || /تخدير\s*عام|التخدير\s*العام/.test(input.titleAr)
  const aboutLaOrRad = /local\s+an(a)?esthe|radiograph|x-?ray/i.test(input.titleEn) || /تخدير\s*موضعي|التخدير\s*الموضعي|الأشعة|أشعة/.test(input.titleAr)
  if (input.kind !== 'ga' && aboutGa) errors.kind = 'إقرار التخدير العام نوعه «تخدير عام».'
  else if (input.kind !== 'module' && aboutLaOrRad) errors.kind = 'التخدير الموضعي والأشعة وحدات مشتركة فقط، ولا يكون لهما إقرار مستقل.'
  if (input.kind === 'procedure') {
    if (!input.specialtyId) errors.specialtyId = 'اختر التخصص.'
    if (!input.procedureId) errors.procedureId = 'اختر الإجراء.'
  }
  if (input.kind !== 'module' && specialtyCode === DC_MODULES_ONLY_SPECIALTY) errors.specialtyId = 'تخصص الأشعة للوحدات المشتركة فقط.'
  return errors
}

export function validateCatalogueEntry(input: { code: string; nameAr: string; nameEn: string }, kind: 'specialty' | 'procedure'): DcFieldErrors<'code' | 'nameAr' | 'nameEn'> {
  const errors: DcFieldErrors<'code' | 'nameAr' | 'nameEn'> = {}
  const code = normalizeCatalogueCode(input.code, kind)
  if (!code) errors.code = 'الرمز مطلوب.'
  else if (kind === 'specialty' && !DC_SPECIALTY_CODE.test(code)) errors.code = 'رمز التخصص بأحرف إنجليزية صغيرة وأرقام و _ . - مثل oral_surgery.'
  else if (kind === 'procedure' && !DC_PROCEDURE_CODE.test(code)) errors.code = 'رمز الإجراء بأحرف إنجليزية كبيرة وأرقام و . _ - مثل ENDO-RCT.'
  if (input.nameAr.trim().length < 2) errors.nameAr = 'الاسم العربي مطلوب.'
  if (input.nameEn.trim().length < 2) errors.nameEn = 'الاسم الإنجليزي مطلوب.'
  return errors
}

export function normalizeCatalogueCode(code: string, kind: 'specialty' | 'procedure'): string {
  return kind === 'specialty' ? code.trim().toLowerCase() : code.trim().toUpperCase()
}

/** Both reviewer names and the approval date are required; the date can't be in the future. `today` is YYYY-MM-DD. */
export function validatePublish(input: DcPublishInput, today: string): DcFieldErrors<keyof DcPublishInput> {
  const errors: DcFieldErrors<keyof DcPublishInput> = {}
  if (input.clinicalReviewer.trim().length < 2) errors.clinicalReviewer = 'اكتب اسم المراجع السريري.'
  if (input.legalReviewer.trim().length < 2) errors.legalReviewer = 'اكتب اسم المراجع القانوني.'
  if (!/^\d{4}-\d{2}-\d{2}$/.test(input.approvedOn) || Number.isNaN(Date.parse(input.approvedOn))) errors.approvedOn = 'اختر تاريخ الاعتماد.'
  else if (input.approvedOn > today) errors.approvedOn = 'تاريخ الاعتماد لا يكون في المستقبل.'
  return errors
}

/** YYYY-MM-DD of a local date (a DatePicker value), without the UTC shift of toISOString. */
export function localIsoDate(date: Date): string {
  return `${date.getFullYear()}-${String(date.getMonth() + 1).padStart(2, '0')}-${String(date.getDate()).padStart(2, '0')}`
}
