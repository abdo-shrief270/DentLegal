import { describe, expect, it } from 'vitest'
import { parseDcBody } from '~/utils/dcBody'
import { hasRiskRate, normalizeTemplateInput, sectionWarnings, validatePublish, validateTemplateInput, versionWarnings } from '~/utils/dcRules'
import type { DcSection } from '~/types/dc'

const section = (patch: Partial<DcSection> = {}): DcSection => ({
  ordinal: 1, sectionType: 'risks', condition: 'always', dedupeKey: null, bodyAr: 'نص', bodyEn: 'Text', editPolicy: 'locked', mandatory: true, reviewOnChange: false, ...patch,
})
const codes = (s: DcSection) => sectionWarnings(s).map((w) => w.code)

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

describe('section warnings', () => {
  it('flags a missing language', () => {
    expect(codes(section({ bodyEn: '  ' }))).toContain('missing_language')
    expect(sectionWarnings(section({ bodyAr: '' })).find((w) => w.code === 'missing_language')?.lang).toBe('ar')
  })

  it('flags percentages and numeric risk rates in either language', () => {
    for (const text of ['يحدث لدى 30% من المرضى', 'نسبة ١٥ ٪', 'in 1 in 100 cases', 'a 5 percent risk', 'risk of about 2', 'يحدث في 1 من كل 20 حالة', 'معدل 3 حالات']) {
      expect(hasRiskRate(text), text).toBe(true)
    }
    for (const text of ['قد يحدث ألم مؤقت', 'Avoid rinsing for 24 hours', 'السن رقم {{tooth}}', 'من 2 إلى 3 أيام']) {
      expect(hasRiskRate(text), text).toBe(false)
    }
    expect(codes(section({ bodyAr: 'تحدث لدى 30% من المرضى' }))).toContain('risk_rate')
  })

  it('flags LA and radiography text outside their condition, and not inside it', () => {
    expect(codes(section({ bodyAr: 'يُعطى التخدير الموضعي قبل البدء' }))).toContain('la_outside_condition')
    expect(codes(section({ bodyEn: 'Local anaesthetic is given first' }))).toContain('la_outside_condition')
    expect(codes(section({ condition: 'local_anaesthesia', bodyAr: 'يُعطى التخدير الموضعي', bodyEn: 'Local anesthesia is given' }))).not.toContain('la_outside_condition')
    expect(codes(section({ bodyAr: 'قد تُستخدم الأشعة' }))).toContain('radiography_outside_condition')
    expect(codes(section({ bodyEn: 'A CBCT scan is taken' }))).toContain('radiography_outside_condition')
    expect(codes(section({ condition: 'radiography', bodyAr: 'صورة بانورامية', bodyEn: 'A panoramic X-ray' }))).toEqual([])
    // General anaesthesia is a separate consent, not LA text.
    expect(codes(section({ bodyAr: 'تحت التخدير العام', bodyEn: 'under general anaesthesia' }))).toEqual([])
  })

  it('requires the LA and radiography section types to carry their condition', () => {
    expect(codes(section({ sectionType: 'local_anaesthesia' }))).toContain('la_type_condition')
    expect(codes(section({ sectionType: 'radiography', condition: 'radiography' }))).not.toContain('radiography_type_condition')
  })

  it('flags unknown or mismatched placeholders and a bad dedupe key', () => {
    expect(codes(section({ bodyAr: 'السن {{tooth}}', bodyEn: 'Tooth' }))).toContain('placeholder_mismatch')
    expect(codes(section({ bodyAr: '{{name}}', bodyEn: '{{name}}' }))).toContain('unknown_placeholder')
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

  it('requires both reviewers and a past or present approval date to publish', () => {
    const today = '2026-12-18'
    expect(Object.keys(validatePublish({ clinicalReviewer: '', legalReviewer: '', approvedOn: '' }, today))).toEqual(['clinicalReviewer', 'legalReviewer', 'approvedOn'])
    expect(validatePublish({ clinicalReviewer: 'د. سلمى', legalReviewer: 'أ. خالد', approvedOn: '2026-12-19' }, today)).toEqual({ approvedOn: expect.stringContaining('المستقبل') })
    expect(validatePublish({ clinicalReviewer: 'د. سلمى', legalReviewer: 'أ. خالد', approvedOn: today }, today)).toEqual({})
  })
})
