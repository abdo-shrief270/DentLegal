// Fake /api/v1/admin/dc for the dashboard's mock mode (docs/dental-consent-api.md §6). In memory, synthetic data only;
// it applies the contract's rules: module ⇒ not selectable, sections are replaced only on a draft, publishing needs both
// reviewers and the approval date and archives the previous published version.
import { ApiError } from '~/types/client'
import type { DcAdminApi, DcProcedure, DcSection, DcSpecialty, DcTemplateDetail, DcTemplateSummary, DcVersion } from '~/types/dc'
import { DC_PROCEDURES, DC_SPECIALTIES, DC_REVIEW, DC_TEMPLATE_SEEDS } from './dcData'
import { parseTemplateFile } from './dcImport'
import { localIsoDate, validatePublish } from '~/utils/dcRules'

const clone = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T

export function createDcMocks(wait: () => Promise<void>): DcAdminApi {
  let seq = 0
  const newId = (prefix: string) => `${prefix}-${Date.now().toString(36)}-${(++seq).toString(36)}`
  const now = () => new Date().toISOString()

  const specialties: DcSpecialty[] = clone(DC_SPECIALTIES)
  const procedures: DcProcedure[] = clone(DC_PROCEDURES)
  const templates: (Omit<DcTemplateSummary, 'currentVersionNo' | 'hasDraft'> & { currentVersionId: string | null })[] = []
  const versions: DcVersion[] = []

  for (const seed of DC_TEMPLATE_SEEDS) {
    const tpl = { ...clone(seed.summary), currentVersionId: null as string | null }
    templates.push(tpl)
    seed.versions.forEach((v, i) => {
      const id = `${tpl.id}-v${i + 1}`
      const published = v.status !== 'draft'
      versions.push({
        id, templateId: tpl.id, versionNo: i + 1, status: v.status, layout: 'side_by_side',
        clinicalReviewer: published ? DC_REVIEW.clinicalReviewer : null, legalReviewer: published ? DC_REVIEW.legalReviewer : null,
        approvedOn: v.publishedAt ? v.publishedAt.slice(0, 10) : null, publishedAt: v.publishedAt ?? null, createdAt: v.publishedAt ?? '2026-12-12T09:00:00Z',
        sections: v.sections.map((s, j) => ({ ...clone(s), id: `${id}-s${j + 1}`, ordinal: j + 1 })),
      })
      if (v.status === 'published') tpl.currentVersionId = id
    })
    const proc = procedures.find((p) => p.id === tpl.procedureId)
    if (proc) proc.templateId = tpl.id
  }

  const notFound = (what: string) => new ApiError('not_found', `لم يتم العثور على ${what}.`)
  const invalid = (fields: Record<string, string>) => new ApiError('validation_failed', Object.values(fields)[0]!, { fields })
  const findSpecialty = (id: string) => specialties.find((s) => s.id === id) ?? (() => { throw notFound('التخصص') })()
  const findProcedure = (id: string) => procedures.find((p) => p.id === id) ?? (() => { throw notFound('الإجراء') })()
  const findTemplate = (id: string) => templates.find((t) => t.id === id) ?? (() => { throw notFound('القالب') })()
  const findVersion = (id: string) => versions.find((v) => v.id === id) ?? (() => { throw notFound('الإصدار') })()
  const versionsOf = (templateId: string) => versions.filter((v) => v.templateId === templateId).sort((a, b) => a.versionNo - b.versionNo)

  const summary = (tpl: (typeof templates)[number]): DcTemplateSummary => {
    const { currentVersionId, ...rest } = tpl
    return {
      ...clone(rest),
      currentVersionNo: currentVersionId ? findVersion(currentVersionId).versionNo : null,
      hasDraft: versionsOf(tpl.id).some((v) => v.status === 'draft'),
    }
  }
  const detail = (tpl: (typeof templates)[number]): DcTemplateDetail => ({
    ...summary(tpl), currentVersionId: tpl.currentVersionId,
    versions: versionsOf(tpl.id).reverse().map(({ sections: _s, templateId: _t, ...row }) => clone(row)),
  })

  const checkCodeFree = (list: { id: string; code: string }[], code: string, selfId?: string) => {
    if (list.some((x) => x.code === code && x.id !== selfId)) throw invalid({ code: 'هذا الرمز مستخدم.' })
  }

  const addDraft = (tpl: (typeof templates)[number], sections: DcSection[], layout: DcVersion['layout']): DcVersion => {
    const existing = versionsOf(tpl.id)
    const id = newId('dc-ver')
    const version: DcVersion = {
      id, templateId: tpl.id, versionNo: (existing.at(-1)?.versionNo ?? 0) + 1, status: 'draft', layout,
      clinicalReviewer: null, legalReviewer: null, approvedOn: null, publishedAt: null, createdAt: now(),
      sections: sections.map((s, i) => ({ ...clone(s), id: `${id}-s${i + 1}`, ordinal: i + 1 })),
    }
    versions.push(version)
    tpl.updatedAt = now()
    return version
  }

  return {
    async listSpecialties() {
      await wait()
      return clone([...specialties].sort((a, b) => a.ordinal - b.ordinal))
    },
    async createSpecialty(input) {
      await wait()
      checkCodeFree(specialties, input.code)
      const row = { ...clone(input), id: newId('dc-sp') }
      specialties.push(row)
      return clone(row)
    },
    async updateSpecialty(id, patch) {
      await wait()
      const row = findSpecialty(id)
      if (patch.code) checkCodeFree(specialties, patch.code, id)
      Object.assign(row, clone(patch))
      return clone(row)
    },
    async listProcedures(specialtyId) {
      await wait()
      return clone(procedures.filter((p) => !specialtyId || p.specialtyId === specialtyId))
    },
    async createProcedure(input) {
      await wait()
      findSpecialty(input.specialtyId)
      checkCodeFree(procedures, input.code)
      const row: DcProcedure = { ...clone(input), id: newId('dc-pr'), templateId: null }
      procedures.push(row)
      return clone(row)
    },
    async updateProcedure(id, patch) {
      await wait()
      const row = findProcedure(id)
      if (patch.code) checkCodeFree(procedures, patch.code, id)
      if (patch.specialtyId) findSpecialty(patch.specialtyId)
      Object.assign(row, clone(patch))
      return clone(row)
    },
    async listTemplates(f) {
      await wait()
      const q = f.q?.trim().toLowerCase()
      return templates
        .filter((t) => (!f.kind || t.kind === f.kind) && (!f.specialtyId || t.specialtyId === f.specialtyId) && (!f.status || t.status === f.status)
          && (!q || [t.code, t.titleAr, t.titleEn].some((s) => s.toLowerCase().includes(q))))
        .map(summary)
    },
    async createTemplate(input) {
      await wait()
      checkCodeFree(templates, input.code)
      if (input.kind === 'procedure' && (!input.specialtyId || !input.procedureId)) throw invalid({ procedure_id: 'قالب الإجراء يحتاج التخصص والإجراء.' })
      if (input.specialtyId) findSpecialty(input.specialtyId)
      const proc = input.procedureId ? findProcedure(input.procedureId) : null
      const tpl = {
        id: newId('dc-tpl'), code: input.code, kind: input.kind, specialtyId: input.specialtyId, procedureId: input.kind === 'procedure' ? input.procedureId : null,
        titleAr: input.titleAr, titleEn: input.titleEn, selectable: input.kind === 'module' ? false : input.selectable, status: 'active' as const,
        updatedAt: now(), currentVersionId: null,
      }
      templates.push(tpl)
      if (proc && !proc.templateId) proc.templateId = tpl.id
      addDraft(tpl, [], 'side_by_side')
      return detail(tpl)
    },
    async getTemplate(id) {
      await wait()
      return detail(findTemplate(id))
    },
    async updateTemplate(id, patch) {
      await wait()
      const tpl = findTemplate(id)
      if (patch.titleAr !== undefined) tpl.titleAr = patch.titleAr
      if (patch.titleEn !== undefined) tpl.titleEn = patch.titleEn
      if (patch.selectable !== undefined) tpl.selectable = tpl.kind === 'module' ? false : patch.selectable
      tpl.updatedAt = now()
      return detail(tpl)
    },
    async retireTemplate(id) {
      await wait()
      const tpl = findTemplate(id)
      tpl.status = 'retired'
      tpl.updatedAt = now()
      return detail(tpl)
    },
    async newDraftVersion(templateId) {
      await wait()
      const tpl = findTemplate(templateId)
      if (tpl.status === 'retired') throw new ApiError('template_retired', 'القالب متقاعد: لا تُضاف إليه إصدارات.')
      const list = versionsOf(templateId)
      if (list.some((v) => v.status === 'draft')) throw new ApiError('version_draft_exists', 'للقالب مسودة قائمة. حرّرها أو انشرها أولًا.')
      const latest = list.at(-1)
      return clone(addDraft(tpl, latest?.sections ?? [], latest?.layout ?? 'side_by_side'))
    },
    async getVersion(id) {
      await wait()
      return clone(findVersion(id))
    },
    async saveSections(id, input) {
      await wait()
      const version = findVersion(id)
      if (version.status !== 'draft') throw new ApiError('version_not_draft', 'الإصدار المنشور أو المؤرشف لا يُعدَّل. أنشئ مسودة جديدة.')
      input.sections.forEach((s, i) => {
        if (!s.sectionType || !s.condition || !s.editPolicy) throw invalid({ [`sections.${i}`]: `القسم ${i + 1} ناقص.` })
      })
      if (input.layout) version.layout = input.layout
      version.sections = input.sections.map((s, i) => ({ ...clone(s), id: `${id}-s${newId('x')}`, ordinal: i + 1, dedupeKey: s.dedupeKey?.trim() || null }))
      findTemplate(version.templateId).updatedAt = now()
      return clone(version)
    },
    async publishVersion(id, input) {
      await wait()
      const version = findVersion(id)
      if (version.status !== 'draft') throw new ApiError('version_not_draft', 'هذا الإصدار ليس مسودة.')
      const errors = validatePublish(input, localIsoDate(new Date()))
      if (Object.keys(errors).length) throw invalid(Object.fromEntries(Object.entries(errors).map(([k, v]) => [k.replace(/[A-Z]/g, (c) => `_${c.toLowerCase()}`), v!])))
      const tpl = findTemplate(version.templateId)
      for (const v of versionsOf(tpl.id)) if (v.status === 'published') v.status = 'archived'
      Object.assign(version, { status: 'published', clinicalReviewer: input.clinicalReviewer.trim(), legalReviewer: input.legalReviewer.trim(), approvedOn: input.approvedOn, publishedAt: now() })
      tpl.currentVersionId = version.id
      tpl.updatedAt = now()
      return clone(version)
    },
    async importTemplate(text, dryRun) {
      await wait()
      const parsed = parseTemplateFile(text)
      const errors = [...parsed.errors]
      const t = parsed.template
      let specialtyId: string | null = null
      let procedureId: string | null = null
      const existing = t ? templates.find((x) => x.code === t.code) : undefined
      if (t) {
        if (t.specialtyCode) {
          specialtyId = specialties.find((s) => s.code === t.specialtyCode)?.id ?? null
          if (!specialtyId) errors.push({ line: null, message: `التخصص «${t.specialtyCode}» غير موجود.` })
        }
        if (t.kind === 'procedure' && t.procedureCode) {
          const proc = procedures.find((p) => p.code === t.procedureCode)
          if (!proc) errors.push({ line: null, message: `الإجراء «${t.procedureCode}» غير موجود.` })
          else if (specialtyId && proc.specialtyId !== specialtyId) errors.push({ line: null, message: `الإجراء «${t.procedureCode}» لا يتبع التخصص «${t.specialtyCode}».` })
          procedureId = proc?.id ?? null
        }
        if (existing?.status === 'retired') errors.push({ line: null, message: `القالب «${t.code}» متقاعد ولا يقبل إصدارًا جديدًا.` })
        if (existing && versionsOf(existing.id).some((v) => v.status === 'draft')) errors.push({ line: null, message: `للقالب «${t.code}» مسودة قائمة. انشرها أو حرّرها قبل الاستيراد.` })
      }
      if (errors.length || !t) throw new ApiError('template_import_invalid', 'الملف لا يطابق صيغة القوالب.', { errors })

      const warnings = [...parsed.warnings]
      if (existing) warnings.unshift({ line: null, message: `القالب «${t.code}» موجود: سيُضاف الملف إليه مسودةً جديدة.` })
      if (dryRun) return { templateId: existing?.id ?? null, versionId: null, warnings }

      let tpl = existing
      if (!tpl) {
        tpl = { id: newId('dc-tpl'), code: t.code, kind: t.kind, specialtyId, procedureId, titleAr: t.titleAr, titleEn: t.titleEn, selectable: t.selectable, status: 'active', updatedAt: now(), currentVersionId: null }
        templates.push(tpl)
        const proc = procedures.find((p) => p.id === procedureId)
        if (proc && !proc.templateId) proc.templateId = tpl.id
      }
      const version = addDraft(tpl, parsed.sections, t.layout)
      return { templateId: tpl.id, versionId: version.id, warnings }
    },
  }
}
