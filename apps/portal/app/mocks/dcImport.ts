// The fake API's reader for one template file, in the format of docs/dental-consent-template-format.md: a `@template`
// block, then `@section` blocks with `key: value` headers and `[ar]` / `[en]` texts. It applies the same checks as the
// back end's parser and ContentRules (utils/dcRules.ts), with 1-based line numbers. The library lookups (specialty and
// procedure codes, re-import rules) are done by the fake API in mocks/dc.ts.
import type { DcCondition, DcEditPolicy, DcImportIssue, DcLayout, DcSection, DcSectionType, DcTemplateKind } from '~/types/dc'
import { DC_NEVER_SELECTABLE } from '~/types/dc'
import { DC_CONDITION_LABELS, DC_EDIT_POLICY_LABELS, DC_KIND_LABELS, DC_LAYOUT_LABELS, DC_SECTION_TYPE_LABELS } from '~/utils/dcLabels'
import { DC_TEMPLATE_CODE, bodyChecks, sectionChecks, validateTemplateInput } from '~/utils/dcRules'

export { DC_IMPORT_SAMPLE } from '~/utils/dcImportSample'

export const DC_IMPORT_MAX_BYTES = 256 * 1024

export interface DcParsedTemplate {
  code: string
  kind: DcTemplateKind
  titleAr: string
  titleEn: string
  selectable: boolean
  layout: DcLayout
  specialtyCode: string | null
  procedureCode: string | null
  /** Line of each template key, for the library checks. */
  lines: Record<string, number>
}

export interface DcParsedFile {
  errors: DcImportIssue[]
  warnings: DcImportIssue[]
  template: DcParsedTemplate | null
  sections: DcSection[]
}

const TEMPLATE_KEYS = ['code', 'kind', 'specialty', 'procedure', 'title_ar', 'title_en', 'layout', 'selectable'] as const
const SECTION_KEYS = ['type', 'condition', 'dedupe_key', 'edit_policy', 'mandatory', 'review_on_change'] as const
const TRUE = ['yes', 'true']
const FALSE = ['no', 'false']

interface Block { line: number; keys: Record<string, { value: string; line: number }>; texts: Partial<Record<'ar' | 'en', { lines: string[]; start: number; line: number }>> }

const oneOf = (labels: Record<string, unknown>) => Object.keys(labels).join(', ')

export function parseTemplateFile(input: string): DcParsedFile {
  const errors: DcImportIssue[] = []
  const warnings: DcImportIssue[] = []
  const error = (line: number | null, message: string) => errors.push({ line, message })
  const text = input.replace(/^\uFEFF/, '')
  if (new TextEncoder().encode(text).length > DC_IMPORT_MAX_BYTES) {
    error(null, 'الملف أكبر من 256 كيلوبايت.')
    return { errors, warnings, template: null, sections: [] }
  }

  let template: Block | null = null
  const sections: Block[] = []
  let current: Block | null = null
  let lang: 'ar' | 'en' | null = null
  let startReported = false

  text.replace(/\r\n?/g, '\n').split('\n').forEach((raw, index) => {
    const line = index + 1
    const marker = raw.trim()
    if (marker === '@template') {
      if (template || sections.length) error(line, 'يُسمح بكتلة @template واحدة في أول الملف.')
      else { template = { line, keys: {}, texts: {} }; current = template }
      lang = null
      return
    }
    if (marker === '@section') {
      if (!template && !startReported) { error(line, 'يبدأ الملف بكتلة @template.'); startReported = true }
      current = { line, keys: {}, texts: {} }
      sections.push(current)
      lang = null
      return
    }
    if (marker === '[ar]' || marker === '[en]') {
      const l = marker === '[ar]' ? 'ar' : 'en'
      if (!current || current === template) { error(line, `${marker} خارج كتلة @section.`); lang = null; return }
      if (current.texts[l]) { error(line, `${marker} مكرر في القسم نفسه.`); lang = null; return }
      current.texts[l] = { lines: [], start: line + 1, line }
      lang = l
      return
    }
    if (lang && current) { current.texts[lang]!.lines.push(raw); return }
    if (!marker || marker.startsWith('#')) return
    if (!current) {
      if (!startReported) { error(line, 'يبدأ الملف بكتلة @template.'); startReported = true }
      return
    }
    const kv = /^([A-Za-z_]+)\s*:\s*(.*)$/.exec(marker)
    if (!kv) { error(line, 'متوقَّع سطر بصيغة key: value.'); return }
    const key = kv[1]!.toLowerCase()
    const allowed: readonly string[] = current === template ? TEMPLATE_KEYS : SECTION_KEYS
    if (!allowed.includes(key)) { error(line, `مفتاح غير معروف «${key}». المتاح: ${allowed.join(', ')}.`); return }
    if (current.keys[key]) { error(line, `المفتاح «${key}» مكرر.`); return }
    const value = kv[2]!.trim()
    current.keys[key] = { value: value === '-' ? '' : value, line }
  })

  if (!template) {
    if (!startReported) error(1, 'يبدأ الملف بكتلة @template.')
    return { errors, warnings, template: null, sections: [] }
  }
  const t = template as Block
  const get = (b: Block, key: string) => b.keys[key]?.value ?? ''
  const at = (b: Block, key: string) => b.keys[key]?.line ?? b.line
  const bool = (b: Block, key: string, fallback: boolean) => {
    const v = get(b, key).toLowerCase()
    if (!v) return fallback
    if (TRUE.includes(v)) return true
    if (FALSE.includes(v)) return false
    error(at(b, key), `«${key}» قيمته yes أو no.`)
    return fallback
  }
  const enumValue = <T extends string>(b: Block, key: string, labels: Record<T, unknown>, fallback: T | null): T | null => {
    const v = get(b, key)
    if (!v) {
      if (fallback === null) error(b.line, `المفتاح «${key}» مطلوب.`)
      return fallback
    }
    if (!(v in labels)) { error(at(b, key), `«${key}» إحدى القيم: ${oneOf(labels)}.`); return fallback }
    return v as T
  }

  // ---------- @template ----------
  const code = get(t, 'code')
  if (!code) error(t.line, 'المفتاح «code» مطلوب.')
  else if (!DC_TEMPLATE_CODE.test(code)) error(at(t, 'code'), 'الرمز من 2 إلى 80 حرفًا: A–Z و0–9 و . _ -')
  const kind = enumValue<DcTemplateKind>(t, 'kind', DC_KIND_LABELS, null)
  const layout = enumValue<DcLayout>(t, 'layout', DC_LAYOUT_LABELS, 'side_by_side')!
  const titleAr = get(t, 'title_ar')
  const titleEn = get(t, 'title_en')
  for (const [key, title] of [['title_ar', titleAr], ['title_en', titleEn]] as const) {
    if (!title) error(t.line, `المفتاح «${key}» مطلوب.`)
    else if (title.length > 200) error(at(t, key), `«${key}» حتى 200 حرف.`)
  }
  if (titleAr && !/\p{Script=Arabic}/u.test(titleAr)) error(at(t, 'title_ar'), 'العنوان العربي بلا حروف عربية.')
  const selectable = bool(t, 'selectable', !kind || !DC_NEVER_SELECTABLE.includes(kind))
  const specialtyCode = get(t, 'specialty') || null
  const procedureCode = get(t, 'procedure') || null
  if (kind && DC_NEVER_SELECTABLE.includes(kind) && selectable) error(at(t, 'selectable'), kind === 'module' ? 'الوحدة المشتركة لا تكون selectable: yes.' : 'هذا النوع لا يكون selectable: yes.')
  if (kind === 'procedure' && !specialtyCode) error(t.line, 'قالب الإجراء يحتاج «specialty».')
  if (kind === 'procedure' && !procedureCode) error(t.line, 'قالب الإجراء يحتاج «procedure».')
  if (kind && kind !== 'procedure' && procedureCode) error(at(t, 'procedure'), '«procedure» لقالب الإجراء فقط.')
  if (kind && code && titleAr && titleEn) {
    const problems = validateTemplateInput({ code, kind, titleAr, titleEn, selectable: false, specialtyId: null, procedureId: null })
    if (problems.kind) error(at(t, 'kind'), problems.kind)
  }

  // ---------- @section ----------
  if (!sections.length) error(null, 'لا توجد أقسام: أضف كتلة @section واحدة على الأقل.')
  const parsed: DcSection[] = sections.map((b, i) => {
    const sectionType = enumValue<DcSectionType>(b, 'type', DC_SECTION_TYPE_LABELS, null) ?? 'general'
    const condition = enumValue<DcCondition>(b, 'condition', DC_CONDITION_LABELS, 'always')!
    const editPolicy = enumValue<DcEditPolicy>(b, 'edit_policy', DC_EDIT_POLICY_LABELS, 'locked')!
    const dedupeKey = get(b, 'dedupe_key') || null
    const bodies = { ar: '', en: '' }
    for (const l of ['ar', 'en'] as const) {
      const block = b.texts[l]
      if (!block) { error(b.line, `القسم ينقصه [${l}].`); continue }
      let first = 0
      let last = block.lines.length
      while (first < last && !block.lines[first]!.trim()) first++
      while (last > first && !block.lines[last - 1]!.trim()) last--
      bodies[l] = block.lines.slice(first, last).join('\n')
      for (const issue of bodyChecks(bodies[l], l)) {
        const line = issue.line === undefined ? block.line : block.start + first + issue.line
        ;(issue.severity === 'error' ? errors : warnings).push({ line, message: issue.message })
      }
    }
    const section: DcSection = {
      ordinal: i + 1, sectionType, condition, dedupeKey, bodyAr: bodies.ar, bodyEn: bodies.en, editPolicy,
      mandatory: bool(b, 'mandatory', false), reviewOnChange: bool(b, 'review_on_change', false),
    }
    // Body problems were reported above with their lines; these are the section's own rules.
    for (const issue of sectionChecks(section, kind ?? 'general')) {
      if (issue.lang !== null) continue
      ;(issue.severity === 'error' ? errors : warnings).push({ line: issue.code === 'dedupe_key_format' ? at(b, 'dedupe_key') : b.line, message: issue.message })
    }
    return section
  })

  const byLine = (a: DcImportIssue, b: DcImportIssue) => (a.line ?? 0) - (b.line ?? 0)
  errors.sort(byLine)
  warnings.sort(byLine)
  const lines = Object.fromEntries(Object.entries(t.keys).map(([k, v]) => [k, v.line]))
  return {
    errors, warnings, sections: parsed,
    template: errors.length || !kind ? null : { code, kind, titleAr, titleEn, selectable, layout, specialtyCode, procedureCode, lines },
  }
}
