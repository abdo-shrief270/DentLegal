import { describe, expect, it } from 'vitest'
import { parseDcBody } from '~/utils/dcBody'
import { bodyChecks, hasRiskRate, normalizeCatalogueCode, normalizeTemplateInput, sectionChecks, validateCatalogueEntry, validatePublish, validateTemplateInput, versionWarnings } from '~/utils/dcRules'
import type { DcSection } from '~/types/dc'

const section = (patch: Partial<DcSection> = {}): DcSection => ({
  ordinal: 1, sectionType: 'risks', condition: 'always', dedupeKey: null, bodyAr: 'نص', bodyEn: 'Text', editPolicy: 'locked', mandatory: false, reviewOnChange: false, ...patch,
})
const codes = (s: DcSection, kind: 'procedure' | 'general' | 'ga' | 'module' = 'procedure') => sectionChecks(s, kind).map((w) => w.code)
const severity = (s: DcSection, code: string) => sectionChecks(s, 'procedure').find((w) => w.code === code)?.severity

describe('template body syntax', () => {
  it('reads paragraphs, bullets, bold and placeholders', () => {
    const body = parseDcBody('سطر أول\nسطر ثانٍ للسن {{tooth}}\n\n- بند **مهم** جدًا\n- بند في {{ area }}\nفقرة بعد القائمة')
    expect(body.blocks.map((b) => b.type)).toEqual(['p', 'ul', 'p'])
    const [p, ul] = body.blocks as [Extract<typeof body.blocks[number], { type: 'p' }>, Extract<typeof body.blocks[number], { type: 'ul' }>]
    expect(p.lines).toHaveLength(2)
    expect(p.lines[1]).toContainEqual({ text: 'tooth', bold: false, placeholder: 'tooth' })
    expect(ul.items[0]).toEqual([
      { text: 'بند ', bold: false, placeholder: null }, { text: 'مهم', bold: true, placeholder: null }, { text: ' جدًا', bold: false, placeholder: null },
    ])
    expect(body.placeholders).toEqual(['tooth', 'area'])
    expect(body.unknownPlaceholders).toEqual([])
  })

  it('keeps an unpaired ** as text and reports its line', () => {
    const body = parseDcBody('first\n**open but never closed')
    expect(body.unbalancedBoldLines).toEqual([2])
    expect(body.blocks[0]).toMatchObject({ type: 'p' })
    const lastLine = (body.blocks[0] as { lines: { text: string }[][] }).lines[1]!
    expect(lastLine.map((x) => x.text).join('')).toBe('**open but never closed')
  })

  it('reports placeholders outside the known list', () => {
    expect(parseDcBody('{{patient_name}} and {{tooth}}').unknownPlaceholders).toEqual(['patient_name'])
  })
})

describe('section checks (mirror of the server content rules)', () => {
  it('refuses a missing language and text without its script', () => {
    expect(codes(section({ bodyEn: '  ' }))).toContain('missing_language')
    expect(sectionChecks(section({ bodyAr: '' }), 'procedure').find((w) => w.code === 'missing_language')).toMatchObject({ lang: 'ar', severity: 'error' })
    expect(codes(section({ bodyAr: 'Text only' }))).toContain('no_arabic_letters')
    expect(codes(section({ bodyEn: 'نص فقط' }))).toContain('no_latin_letters')
  })

  it('refuses percentages and numeric risk rates in either language', () => {
    for (const text of ['يحدث لدى 30% من المرضى', 'نسبة ١٥ ٪', 'in 1 in 100 cases', 'a 5 percent risk', '1 out of 50', 'يحدث في 1 من كل 20 حالة', '3 لكل 1000']) {
      expect(hasRiskRate(text), text).toBe(true)
    }
    for (const text of ['قد يحدث ألم مؤقت', 'Avoid rinsing for 24 hours', 'السن رقم {{tooth}}', 'من 2 إلى 3 أيام', 'risk of about 2']) {
      expect(hasRiskRate(text), text).toBe(false)
    }
    expect(severity(section({ bodyAr: 'تحدث لدى 30% من المرضى' }), 'percentage')).toBe('error')
    expect(severity(section({ bodyEn: 'Happens in 1 in 100 cases' }), 'risk_rate')).toBe('error')
  })

  it('reports the 0-based line of a body problem', () => {
    const issues = bodyChecks('Line one\n- line **two\nabout 5%', 'en')
    expect(issues.map((i) => [i.code, i.line])).toEqual([['unbalanced_bold', 1], ['percentage', 2]])
  })

  it('warns on a rate in words and on bullets written with *, without blocking', () => {
    expect(severity(section({ bodyEn: 'About one in a thousand patients' }), 'risk_rate_words')).toBe('warning')
    expect(severity(section({ bodyAr: '• بند' }), 'bullet_style')).toBe('warning')
  })

  it('refuses unknown placeholders, unclosed ones and HTML', () => {
    expect(codes(section({ bodyAr: '{{name}}', bodyEn: '{{name}}' }))).toContain('unknown_placeholder')
    expect(codes(section({ bodyEn: 'Tooth {{tooth' }))).toContain('placeholder_open')
    expect(codes(section({ bodyEn: '<b>Text</b>' }))).toContain('html')
  })

  it('warns on LA and radiography text in an unconditional section, but not in a module or inside the condition', () => {
    expect(severity(section({ bodyAr: 'يُعطى التخدير الموضعي قبل البدء' }), 'la_outside_condition')).toBe('warning')
    expect(codes(section({ bodyEn: 'Local anaesthetic is given first' }))).toContain('la_outside_condition')
    expect(codes(section({ condition: 'local_anaesthesia', bodyAr: 'يُعطى التخدير الموضعي', bodyEn: 'Local anesthesia is given' }))).not.toContain('la_outside_condition')
    expect(codes(section({ bodyAr: 'قد تُستخدم الأشعة' }))).toContain('radiography_outside_condition')
    expect(codes(section({ bodyEn: 'A CBCT scan is taken' }))).toContain('radiography_outside_condition')
    expect(codes(section({ condition: 'radiography', bodyAr: 'صورة بانورامية', bodyEn: 'A panoramic X-ray' }))).toEqual([])
    expect(codes(section({ bodyAr: 'قد تُستخدم الأشعة', bodyEn: 'An X-ray' }), 'module')).toEqual([])
  })

  it('warns when a non-GA template mentions general anaesthesia', () => {
    expect(codes(section({ bodyAr: 'تحت التخدير العام', bodyEn: 'under general anaesthesia' }))).toEqual(['ga_mention'])
    expect(codes(section({ bodyAr: 'تحت التخدير العام', bodyEn: 'under general anaesthesia' }), 'ga')).toEqual([])
  })

  it('requires the LA and radiography section types to carry their condition outside a module', () => {
    expect(severity(section({ sectionType: 'local_anaesthesia' }), 'la_type_condition')).toBe('error')
    expect(codes(section({ sectionType: 'local_anaesthesia' }), 'module')).not.toContain('la_type_condition')
    expect(codes(section({ sectionType: 'radiography', condition: 'radiography' }))).not.toContain('radiography_type_condition')
  })

  it('flags mismatched placeholders and a bad dedupe key', () => {
    expect(codes(section({ bodyAr: 'السن {{tooth}}', bodyEn: 'Tooth' }))).toContain('placeholder_mismatch')
    expect(codes(section({ dedupeKey: 'Ack Read' }))).toContain('dedupe_key_format')
    expect(codes(section({ dedupeKey: 'ack.read_understood' }))).toEqual([])
  })

  it('flags an empty version and a dedupe key used twice', () => {
    expect(versionWarnings([]).map((w) => w.code)).toEqual(['no_sections'])
    expect(versionWarnings([{ dedupeKey: 'a' }, { dedupeKey: 'a' }, { dedupeKey: null }]).map((w) => w.code)).toEqual(['duplicate_dedupe_key'])
  })
})

describe('form validators', () => {
  const input = { code: 'endo-rct', kind: 'procedure' as const, specialtyId: 'sp', procedureId: 'pr', titleAr: 'علاج', titleEn: 'RCT', selectable: true }

  it('forces a module off selection and drops the procedure of a non-procedure template', () => {
    expect(normalizeTemplateInput({ ...input, kind: 'module' })).toMatchObject({ selectable: false, procedureId: null, code: 'ENDO-RCT' })
    expect(normalizeTemplateInput(input)).toMatchObject({ selectable: true, procedureId: 'pr' })
  })

  it('validates the template form', () => {
    expect(validateTemplateInput(input)).toEqual({})
    expect(Object.keys(validateTemplateInput({ ...input, code: 'endo rct', titleEn: ' ', procedureId: null }))).toEqual(['code', 'titleEn', 'procedureId'])
    expect(validateTemplateInput({ ...input, kind: 'general', specialtyId: null, procedureId: null })).toEqual({})
  })

  it('mirrors the server kind rules: GA is its own kind, LA and radiography are modules, radiology holds modules', () => {
    expect(validateTemplateInput({ ...input, code: 'PED-GA' })).toHaveProperty('kind')
    expect(validateTemplateInput({ ...input, titleEn: 'Consent under general anaesthesia' })).toHaveProperty('kind')
    expect(validateTemplateInput({ ...input, kind: 'ga', code: 'PED-GA', procedureId: null })).toEqual({})
    expect(validateTemplateInput({ ...input, titleAr: 'إقرار الأشعة' })).toHaveProperty('kind')
    expect(validateTemplateInput({ ...input, kind: 'module', titleAr: 'إقرار الأشعة' })).toEqual({})
    expect(validateTemplateInput({ ...input, kind: 'general', procedureId: null }, 'radiology')).toHaveProperty('specialtyId')
    expect(validateTemplateInput({ ...input, kind: 'module', procedureId: null }, 'radiology')).toEqual({})
  })

  it('validates catalogue codes: specialties lower case, procedures upper case', () => {
    expect(normalizeCatalogueCode(' Oral_Surgery ', 'specialty')).toBe('oral_surgery')
    expect(normalizeCatalogueCode('endo-rct', 'procedure')).toBe('ENDO-RCT')
    expect(validateCatalogueEntry({ code: 'oral_surgery', nameAr: 'جراحة', nameEn: 'Surgery' }, 'specialty')).toEqual({})
    expect(validateCatalogueEntry({ code: 'oral surgery', nameAr: 'جراحة', nameEn: 'Surgery' }, 'specialty')).toHaveProperty('code')
    expect(validateCatalogueEntry({ code: 'ENDO-RCT', nameAr: 'ع', nameEn: '' }, 'procedure')).toEqual({ nameAr: expect.any(String), nameEn: expect.any(String) })
  })

  it('requires both reviewers and a past or present approval date to publish', () => {
    const today = '2026-12-18'
    expect(Object.keys(validatePublish({ clinicalReviewer: '', legalReviewer: '', approvedOn: '' }, today))).toEqual(['clinicalReviewer', 'legalReviewer', 'approvedOn'])
    expect(validatePublish({ clinicalReviewer: 'د. سلمى', legalReviewer: 'أ. خالد', approvedOn: '2026-12-19' }, today)).toEqual({ approvedOn: expect.stringContaining('المستقبل') })
    expect(validatePublish({ clinicalReviewer: 'د. سلمى', legalReviewer: 'أ. خالد', approvedOn: today }, today)).toEqual({})
  })
})
