// The fake API's reader for one template file. The authoritative format is docs/dental-consent-template-format.md on
// the back end; this reader covers the same idea (a header of `key: value` lines, then `## <section_type>` blocks with
// their attributes and `[ar]` / `[en]` bodies) so the import page can be exercised with line-numbered findings.
import type { DcCondition, DcEditPolicy, DcImportIssue, DcLayout, DcSection, DcSectionType, DcTemplateInput, DcTemplateKind } from '~/types/dc'
import { DC_CONDITION_LABELS, DC_EDIT_POLICY_LABELS, DC_KIND_LABELS, DC_LAYOUT_LABELS, DC_SECTION_TYPE_LABELS } from '~/utils/dcLabels'
import { DC_CODE_PATTERN, sectionWarnings, versionWarnings } from '~/utils/dcRules'

export { DC_IMPORT_SAMPLE } from '~/utils/dcImportSample'

export interface DcParsedFile {
  errors: DcImportIssue[]
  warnings: DcImportIssue[]
  template: (DcTemplateInput & { specialtyCode: string | null; procedureCode: string | null; layout: DcLayout }) | null
  sections: DcSection[]
}

const HEADER_KEYS = ['code', 'kind', 'specialty', 'procedure', 'title_ar', 'title_en', 'selectable', 'layout'] as const
const SECTION_KEYS = ['condition', 'edit_policy', 'mandatory', 'review_on_change', 'dedupe_key'] as const
const YES = ['yes', 'true', '1', 'نعم']
const NO = ['no', 'false', '0', 'لا']

export function parseTemplateFile(text: string): DcParsedFile {
  const errors: DcImportIssue[] = []
  const warnings: DcImportIssue[] = []
  const header: Record<string, { value: string; line: number }> = {}
  const sections: (DcSection & { line: number })[] = []
  let current: (DcSection & { line: number }) | null = null
  let lang: 'ar' | 'en' | null = null
  const bodies: { ar: string[]; en: string[] } = { ar: [], en: [] }

  const bool = (value: string, line: number, key: string) => {
    if (YES.includes(value.toLowerCase())) return true
    if (NO.includes(value.toLowerCase())) return false
    errors.push({ line, message: `القيمة «${value}» في ${key} ليست yes أو no.` })
    return false
  }
  const closeSection = () => {
    if (!current) return
    current.bodyAr = bodies.ar.join('\n').trim()
    current.bodyEn = bodies.en.join('\n').trim()
    if (!bodies.ar.length && !bodies.en.length) errors.push({ line: current.line, message: 'القسم بلا نص: أضف [ar] و[en].' })
    bodies.ar = []; bodies.en = []; lang = null
  }

  text.replace(/\r\n?/g, '\n').split('\n').forEach((raw, i) => {
    const line = i + 1
    const trimmed = raw.trim()
    const heading = /^##\s+(\S+)\s*$/.exec(trimmed)
    if (heading) {
      closeSection()
      const type = heading[1]!
      if (!(type in DC_SECTION_TYPE_LABELS)) errors.push({ line, message: `نوع قسم غير معروف «${type}». المتاح: ${Object.keys(DC_SECTION_TYPE_LABELS).join(', ')}.` })
      current = { line, ordinal: sections.length + 1, sectionType: type as DcSectionType, condition: 'always', dedupeKey: null, bodyAr: '', bodyEn: '', editPolicy: 'locked', mandatory: true, reviewOnChange: false }
      sections.push(current)
      return
    }
    if (/^\[(ar|en)\]$/.test(trimmed)) {
      if (!current) { errors.push({ line, message: 'نص لغة قبل أول قسم (## نوع_القسم).' }); return }
      lang = trimmed[1] === 'a' ? 'ar' : 'en'
      if (bodies[lang].length) errors.push({ line, message: `[${lang}] مكرر في القسم نفسه.` })
      return
    }
    if (lang) { bodies[lang].push(raw); return }
    if (!trimmed || trimmed.startsWith('#')) return
    const kv = /^([a-z_]+)\s*:\s*(.*)$/.exec(trimmed)
    if (!kv) { errors.push({ line, message: current ? 'سطر غير مفهوم: الخصائص بصيغة key: value قبل [ar] و[en].' : 'سطر غير مفهوم في رأس الملف: الصيغة key: value.' }); return }
    const [, key, value] = kv as unknown as [string, string, string]
    if (!current) {
      if (!(HEADER_KEYS as readonly string[]).includes(key)) { errors.push({ line, message: `مفتاح غير معروف في رأس الملف «${key}».` }); return }
      header[key] = { value: value.trim(), line }
      return
    }
    if (!(SECTION_KEYS as readonly string[]).includes(key)) { errors.push({ line, message: `خاصية قسم غير معروفة «${key}».` }); return }
    const v = value.trim()
    if (key === 'condition') {
      if (v in DC_CONDITION_LABELS) current.condition = v as DcCondition
      else errors.push({ line, message: `شرط غير معروف «${v}». المتاح: ${Object.keys(DC_CONDITION_LABELS).join(', ')}.` })
    } else if (key === 'edit_policy') {
      if (v in DC_EDIT_POLICY_LABELS) current.editPolicy = v as DcEditPolicy
      else errors.push({ line, message: `سياسة تعديل غير معروفة «${v}». المتاح: ${Object.keys(DC_EDIT_POLICY_LABELS).join(', ')}.` })
    } else if (key === 'mandatory') current.mandatory = bool(v, line, key)
    else if (key === 'review_on_change') current.reviewOnChange = bool(v, line, key)
    else current.dedupeKey = v || null
  })
  closeSection()

  const need = (key: (typeof HEADER_KEYS)[number]) => {
    if (!header[key]?.value) errors.push({ line: null, message: `المفتاح «${key}» مطلوب في رأس الملف.` })
    return header[key]?.value ?? ''
  }
  const code = need('code').toUpperCase()
  const kind = need('kind') as DcTemplateKind
  const titleAr = need('title_ar')
  const titleEn = need('title_en')
  if (code && !DC_CODE_PATTERN.test(code)) errors.push({ line: header.code!.line, message: 'الرمز بأحرف إنجليزية كبيرة وأرقام تفصلها شرطات، مثل ENDO-RCT.' })
  if (kind && !(kind in DC_KIND_LABELS)) errors.push({ line: header.kind!.line, message: `نوع قالب غير معروف «${kind}». المتاح: ${Object.keys(DC_KIND_LABELS).join(', ')}.` })
  const layout = (header.layout?.value || 'side_by_side') as DcLayout
  if (!(layout in DC_LAYOUT_LABELS)) errors.push({ line: header.layout!.line, message: 'التخطيط side_by_side أو sequential.' })
  if (kind === 'procedure' && !header.procedure?.value) errors.push({ line: null, message: 'قالب الإجراء يحتاج «procedure» و«specialty».' })
  let selectable = header.selectable ? bool(header.selectable.value, header.selectable.line, 'selectable') : kind !== 'module'
  if (kind === 'module' && selectable) {
    warnings.push({ line: header.selectable!.line, message: 'الوحدة المشتركة لا تُختار منفردة: ستُستورد بـ selectable: no.' })
    selectable = false
  }
  if (!sections.length) errors.push({ line: null, message: 'لا توجد أقسام: كل قسم يبدأ بسطر «## نوع_القسم».' })

  for (const s of sections) for (const w of sectionWarnings(s)) warnings.push({ line: s.line, message: w.message })
  for (const w of versionWarnings(sections)) warnings.push({ line: null, message: w.message })

  return {
    errors, warnings,
    sections: sections.map(({ line: _line, ...s }) => s),
    template: errors.length ? null : {
      code, kind, titleAr, titleEn, selectable, layout, specialtyId: null, procedureId: null,
      specialtyCode: header.specialty?.value.toUpperCase() || null, procedureCode: header.procedure?.value.toUpperCase() || null,
    },
  }
}
