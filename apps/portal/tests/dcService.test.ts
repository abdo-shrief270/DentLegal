import { readdirSync, readFileSync } from 'node:fs'
import { join } from 'node:path'
import { beforeEach, describe, expect, it, vi } from 'vitest'
import { createDcMocks } from '~/mocks/dc'
import { DC_IMPORT_SAMPLE, parseTemplateFile } from '~/mocks/dcImport'
import { createDcHttpApi, type DcRequest } from '~/services/dc'
import { ApiError } from '~/types/client'
import type { DcAdminApi, DcSection } from '~/types/dc'
import { localIsoDate } from '~/utils/dcRules'

const today = () => localIsoDate(new Date())
const reviewers = () => ({ clinicalReviewer: 'د. مراجع تجريبي', legalReviewer: 'أ. مراجع تجريبي', approvedOn: today() })
const section = (patch: Partial<DcSection> = {}): DcSection => ({
  ordinal: 1, sectionType: 'description', condition: 'always', dedupeKey: null, bodyAr: 'وصف تجريبي', bodyEn: 'Demo description', editPolicy: 'locked', mandatory: false, reviewOnChange: false, ...patch,
})

describe('Dental Consent fake API', () => {
  let api: DcAdminApi
  beforeEach(() => { api = createDcMocks(() => Promise.resolve()) })

  it('lists the 14 specialties in order and filters procedures by specialty', async () => {
    const specialties = await api.listSpecialties()
    expect(specialties).toHaveLength(14)
    expect(specialties.map((s) => s.ordinal)).toEqual([...specialties.map((s) => s.ordinal)].sort((a, b) => a - b))
    expect(specialties.map((s) => s.code)).toContain('oral_surgery')
    const endo = specialties.find((s) => s.code === 'endodontics')!
    const procs = await api.listProcedures(endo.id)
    expect(procs.length).toBeGreaterThan(0)
    expect(procs.every((p) => p.specialtyId === endo.id)).toBe(true)
    await expect(api.createSpecialty({ code: 'endodontics', nameAr: 'مكرر', nameEn: 'Dup', ordinal: 15, active: true })).rejects.toMatchObject({ code: 'validation_failed' })
  })

  it('updates a procedure\'s LA and radiography defaults', async () => {
    const [proc] = await api.listProcedures()
    const updated = await api.updateProcedure(proc!.id, { localAnaesthesiaDefault: !proc!.localAnaesthesiaDefault, radiographyDefault: !proc!.radiographyDefault })
    expect(updated).toMatchObject({ localAnaesthesiaDefault: !proc!.localAnaesthesiaDefault, radiographyDefault: !proc!.radiographyDefault })
  })

  it('filters templates by kind, status and search', async () => {
    expect((await api.listTemplates({ kind: 'module' })).every((t) => t.kind === 'module' && !t.selectable)).toBe(true)
    expect((await api.listTemplates({ status: 'retired' })).map((t) => t.code)).toEqual(['LEGACY-XRAY'])
    const [endo] = await api.listTemplates({ q: 'root canal' })
    expect(endo).toMatchObject({ code: 'ENDO-RCT', currentVersionNo: 1, latestVersion: { versionNo: 2, status: 'draft' } })
  })

  it('refuses a selectable module, as the server does, and creates a module with draft version 1', async () => {
    const input = { code: 'MOD-TEST', kind: 'module' as const, specialtyId: null, procedureId: null, titleAr: 'وحدة', titleEn: 'Module', selectable: true }
    await expect(api.createTemplate(input)).rejects.toMatchObject({ code: 'validation_failed', details: { fields: { selectable: [expect.any(String)] } } })
    const tpl = await api.createTemplate({ ...input, selectable: false })
    expect(tpl).toMatchObject({ selectable: false, status: 'active', currentVersionId: null })
    expect(tpl.versions).toEqual([expect.objectContaining({ versionNo: 1, status: 'draft', sectionsCount: 0 })])
    await expect(api.updateTemplate(tpl.id, { selectable: true })).rejects.toMatchObject({ code: 'validation_failed' })
    await expect(api.createTemplate({ ...input, kind: 'general', selectable: true })).rejects.toMatchObject({ code: 'validation_failed' })
  })

  it('edits a draft, publishes it with reviewers, archives the previous one and locks it', async () => {
    const tpl = (await api.listTemplates({ q: 'ENDO-RCT' }))[0]!
    const detail = await api.getTemplate(tpl.id)
    const draft = detail.versions.find((v) => v.status === 'draft')!
    const before = detail.versions.find((v) => v.status === 'published')!
    await expect(api.newDraftVersion(tpl.id)).rejects.toMatchObject({ code: 'version_draft_exists' })

    const { version: saved, warnings } = await api.saveSections(draft.id, { layout: 'sequential', sections: [section(), section({ sectionType: 'risks', ordinal: 7 })] })
    expect(warnings).toEqual([])
    expect(saved.layout).toBe('sequential')
    expect(saved.sections.map((s) => [s.ordinal, s.sectionType])).toEqual([[1, 'description'], [2, 'risks']])

    await expect(api.publishVersion(draft.id, { clinicalReviewer: '', legalReviewer: 'أ. مراجع', approvedOn: '' }))
      .rejects.toMatchObject({ code: 'publish_requires_reviewers', details: { missing: ['clinical_reviewer', 'approved_on'] } })
    const published = await api.publishVersion(draft.id, reviewers())
    expect(published).toMatchObject({ status: 'published', approvedOn: today() })

    const after = await api.getTemplate(tpl.id)
    expect(after.currentVersionId).toBe(draft.id)
    expect(after.versions.find((v) => v.id === before.id)!.status).toBe('archived')
    await expect(api.saveSections(draft.id, { sections: [] })).rejects.toMatchObject({ code: 'version_not_draft' })

    const next = await api.newDraftVersion(tpl.id)
    expect(next).toMatchObject({ versionNo: 3, status: 'draft' })
    expect(next.sections.map((s) => s.sectionType)).toEqual(['description', 'risks'])
  })

  it('retires a template and refuses new drafts on it', async () => {
    const tpl = (await api.listTemplates({ q: 'OS-WISDOM' }))[0]!
    expect((await api.retireTemplate(tpl.id)).status).toBe('retired')
    await expect(api.newDraftVersion(tpl.id)).rejects.toMatchObject({ code: 'template_retired' })
  })

  it('imports a template file: dry run first, then a draft', async () => {
    const dry = await api.importTemplate(DC_IMPORT_SAMPLE, true)
    expect(dry).toMatchObject({ templateId: null, versionId: null, code: 'GEN-FLUORIDE', dryRun: true })
    expect((await api.listTemplates({ q: 'GEN-FLUORIDE' }))).toHaveLength(0)
    const done = await api.importTemplate(DC_IMPORT_SAMPLE, false)
    expect(done).toMatchObject({ code: 'GEN-FLUORIDE', dryRun: false })
    const version = await api.getVersion(done.versionId!)
    expect(version).toMatchObject({ status: 'draft', versionNo: 1 })
    expect(version.sections.map((s) => s.sectionType)).toEqual(['description', 'risks', 'patient_ack'])
    // Re-importing while the newest version is still a draft replaces its sections rather than adding a version.
    const again = await api.importTemplate(DC_IMPORT_SAMPLE, false)
    expect(again).toMatchObject({ templateId: done.templateId, versionId: done.versionId })
  })

  it('reports line-numbered import errors with the warnings alongside', async () => {
    const bad = ['@template', 'code: BAD-ONE', 'kind: procedure', 'colour: red', 'title_ar: إقرار', 'title_en: Consent', '',
      '@section', 'type: nonsense', '[ar]', 'يحدث لدى 5% من المرضى', '[en]', '• A bullet'].join('\n')
    const error = await api.importTemplate(bad, true).catch((e: unknown) => e)
    expect(error).toBeInstanceOf(ApiError)
    expect((error as ApiError).code).toBe('template_import_invalid')
    const details = (error as ApiError).details as { errors: { line: number }[]; warnings: { line: number }[] }
    expect(details.errors.map((e) => e.line)).toEqual(expect.arrayContaining([4, 9, 11]))
    expect(details.warnings.map((e) => e.line)).toContain(13)
  })

  it('refuses to change the kind of an existing code or to import into a retired template', async () => {
    const asGeneral = DC_IMPORT_SAMPLE.replace('code: GEN-FLUORIDE', 'code: ENDO-RCT').replace('kind: procedure', 'kind: general').replace(/^procedure: .*$/m, 'procedure: -')
    await expect(api.importTemplate(asGeneral, true)).rejects.toMatchObject({ code: 'template_import_invalid' })
    const retired = DC_IMPORT_SAMPLE.replace('code: GEN-FLUORIDE', 'code: LEGACY-XRAY').replace('kind: procedure', 'kind: general').replace(/^procedure: .*$/m, 'procedure: -')
    await expect(api.importTemplate(retired, true)).rejects.toMatchObject({ code: 'template_import_invalid' })
  })

  it('maps body problems to the file line they are on', () => {
    const text = DC_IMPORT_SAMPLE.replace('- طعم غير مستحب مؤقت.', '- يحدث لدى 10% من المرضى.')
    const parsed = parseTemplateFile(text)
    const line = text.split('\n').findIndex((l) => l === '- يحدث لدى 10% من المرضى.') + 1
    expect(parsed.errors).toContainEqual({ line, message: expect.stringContaining('نسبة') })
  })
})

// The real demo and module files shipped with the back end (docs/dental-consent-template-format.md).
describe('Dental Consent import of the back end demo files', () => {
  const dir = join(__dirname, '../../../apps/api/database/seeders/consent-templates')
  const files = [
    ...readdirSync(dir).filter((f) => f.endsWith('.txt')).map((f) => join(dir, f)),
    ...readdirSync(join(dir, 'modules')).filter((f) => f.endsWith('.txt')).map((f) => join(dir, 'modules', f)),
  ]

  it('finds the demo files', () => {
    expect(files.length).toBeGreaterThanOrEqual(6)
  })

  it('parses demo-gen-extraction.txt', () => {
    const parsed = parseTemplateFile(readFileSync(join(dir, 'demo-gen-extraction.txt'), 'utf8'))
    expect(parsed.errors).toEqual([])
    expect(parsed.template).toMatchObject({ code: 'DEMO-GEN-EXTRACTION', kind: 'procedure', specialtyCode: 'general', procedureCode: 'GEN-EXTRACTION', layout: 'sequential' })
    expect(parsed.sections.length).toBeGreaterThan(0)
    expect(parsed.sections.every((s) => s.bodyAr.trim() && s.bodyEn.trim())).toBe(true)
  })

  it.each(files.map((f) => [f.slice(dir.length + 1), f]))('%s passes a dry run of the fake API', async (_name, file) => {
    const api = createDcMocks(() => Promise.resolve())
    const res = await api.importTemplate(readFileSync(file, 'utf8'), true)
    expect(res.dryRun).toBe(true)
    expect(res.code).toMatch(/^[A-Z0-9]/)
  })
})

describe('Dental Consent HTTP client', () => {
  function fake(responses: Record<string, unknown>) {
    const calls: { path: string; options: Parameters<DcRequest>[1] }[] = []
    const request = vi.fn(async (path: string, options?: Parameters<DcRequest>[1]) => {
      calls.push({ path, options })
      const key = `${options?.method ?? 'GET'} ${path}${options?.query?.cursor ? `?${options.query.cursor}` : ''}`
      if (!(key in responses)) throw new Error(`unexpected ${key}`)
      const res = responses[key]
      if (res instanceof Error) throw res
      return res
    }) as unknown as DcRequest
    return { api: createDcHttpApi(request), calls }
  }

  it('reads every page of a list and maps snake_case to camelCase', async () => {
    const { api, calls } = fake({
      'GET /api/v1/admin/dc/procedures': { data: [{ id: 'p1', specialty_id: 's1', local_anaesthesia_default: true }], meta: { next_cursor: 'c2' } },
      'GET /api/v1/admin/dc/procedures?c2': { data: [{ id: 'p2', specialty_id: 's1', local_anaesthesia_default: false }], meta: { next_cursor: null } },
    })
    const rows = await api.listProcedures('s1')
    expect(rows).toEqual([{ id: 'p1', specialtyId: 's1', localAnaesthesiaDefault: true }, { id: 'p2', specialtyId: 's1', localAnaesthesiaDefault: false }])
    expect(calls[0]!.options?.query).toEqual({ specialty_id: 's1' })
  })

  it('sends only the filters that are set', async () => {
    const { api, calls } = fake({ 'GET /api/v1/admin/dc/templates': { data: [], meta: { next_cursor: null } } })
    await api.listTemplates({ kind: 'module', specialtyId: null, status: undefined, q: '  ' })
    expect(calls[0]!.options?.query).toEqual({ kind: 'module', per_page: '200' })
  })

  it('forces a module off selection on create', async () => {
    const { api, calls } = fake({ 'POST /api/v1/admin/dc/templates': { data: { id: 't1', versions: [] } } })
    await api.createTemplate({ code: 'MOD-X', kind: 'module', specialtyId: null, procedureId: null, titleAr: 'و', titleEn: 'M', selectable: true })
    expect(calls[0]!.options?.body).toMatchObject({ code: 'MOD-X', kind: 'module', selectable: false, specialty_id: null, title_ar: 'و' })
  })

  it('PUTs the section list without ids, renumbered in order', async () => {
    const { api, calls } = fake({ 'PUT /api/v1/admin/dc/versions/v1/sections': { data: { id: 'v1', sections: [] }, meta: { warnings: [{ field: 'sections.0.body_en', message: 'w' }] } } })
    const res = await api.saveSections('v1', { layout: 'side_by_side', sections: [section({ id: 'old', ordinal: 5, dedupeKey: '  ' }), section({ ordinal: 2, dedupeKey: 'ack.x', reviewOnChange: true })] })
    const body = calls[0]!.options?.body as { layout: string; sections: Record<string, unknown>[] }
    expect(body.layout).toBe('side_by_side')
    expect(body.sections[0]).not.toHaveProperty('id')
    expect(body.sections.map((s) => s.ordinal)).toEqual([1, 2])
    expect(body.sections[0]).toMatchObject({ section_type: 'description', dedupe_key: null, body_ar: 'وصف تجريبي', edit_policy: 'locked' })
    expect(body.sections[1]).toMatchObject({ dedupe_key: 'ack.x', review_on_change: true })
    expect(res).toEqual({ version: { id: 'v1', sections: [] }, warnings: [{ field: 'sections.0.body_en', message: 'w' }] })
  })

  it('publishes with the reviewer fields in snake_case', async () => {
    const { api, calls } = fake({ 'POST /api/v1/admin/dc/versions/v1/publish': { data: { id: 'v1', status: 'published', approved_on: '2026-12-18' } } })
    const v = await api.publishVersion('v1', { clinicalReviewer: 'أ', legalReviewer: 'ب', approvedOn: '2026-12-18' })
    expect(calls[0]!.options?.body).toEqual({ clinical_reviewer: 'أ', legal_reviewer: 'ب', approved_on: '2026-12-18' })
    expect(v).toMatchObject({ status: 'published', approvedOn: '2026-12-18' })
  })

  it('runs an import dry run and normalises its findings', async () => {
    const { api, calls } = fake({
      'POST /api/v1/admin/dc/import': { data: { template_id: null, version_id: null, code: 'X', dry_run: true, warnings: [{ line: 4, message: 'w' }, 'whole file'] } },
    })
    const res = await api.importTemplate('code: X', true)
    expect(calls[0]!.options).toMatchObject({ method: 'POST', body: { text: 'code: X' }, query: { dry_run: '1' } })
    expect(res).toEqual({ templateId: null, versionId: null, code: 'X', dryRun: true, warnings: [{ line: 4, message: 'w' }, { line: null, message: 'whole file' }] })

    const failing = fake({ 'POST /api/v1/admin/dc/import': new ApiError('template_import_invalid', 'bad', { errors: [{ line: 2, message: 'e' }, 'f'], warnings: [{ line: 3, message: 'w' }] }) })
    await expect(failing.api.importTemplate('x', false)).rejects.toMatchObject({ code: 'template_import_invalid', details: { errors: [{ line: 2, message: 'e' }, { line: null, message: 'f' }], warnings: [{ line: 3, message: 'w' }] } })
    expect(failing.calls[0]!.options?.query).toEqual({})
  })
})
