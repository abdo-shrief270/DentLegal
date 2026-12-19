// Fake /api/v1/admin/dc for the dashboard's mock mode, shaped like backend/app/Modules/Consent/Http/Controllers/Admin/*
// and LibraryPresenter. In memory, synthetic data only. It applies the same rules and error codes: module ⇒ never
// selectable, sections are replaced only on a draft (content errors refused, warnings in `meta`), publishing needs both
// reviewers and the date, a non-empty draft and an active template, and archives the previous published version.
// Change proposals (§10) are accepted into a new draft version (never published), refused while a draft exists.
import { ApiError } from '~/types/client'
import type { DcAdminApi, DcFieldWarning, DcImportIssue, DcProcedure, DcProposalDetail, DcProposalRow, DcSection, DcSpecialty, DcTemplateBrief, DcTemplateDetail, DcTemplateKind, DcTemplateRow, DcTemplateSummary, DcVersion, DcVersionRef, DcVersionRow } from '~/types/dc'
import { DC_DEMO_ADMIN, DC_PROCEDURES, DC_PROPOSAL_SEEDS, DC_REVIEW, DC_SPECIALTIES, DC_TEMPLATE_SEEDS, procedureId, specialtyId } from './dcData'
import { parseTemplateFile } from './dcImport'
import { DC_MODULES_ONLY_SPECIALTY, DC_PROCEDURE_CODE, DC_SPECIALTY_CODE, DC_TEMPLATE_CODE, localIsoDate, sectionChecks, validateTemplateInput } from '~/utils/dcRules'

const clone = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T

interface Template { id: string; code: string; kind: DcTemplateKind; specialtyId: string | null; procedureId: string | null; titleAr: string; titleEn: string; selectable: boolean; status: 'active' | 'retired'; currentVersionId: string | null; createdAt: string; updatedAt: string }
type Version = Omit<DcVersion, 'template'>

export function createDcMocks(wait: () => Promise<void>): DcAdminApi {
  let seq = 0
  const newId = (prefix: string) => `${prefix}-${Date.now().toString(36)}-${(++seq).toString(36)}`
  const now = () => new Date().toISOString()

  const specialties: DcSpecialty[] = clone(DC_SPECIALTIES)
  const procedures: DcProcedure[] = clone(DC_PROCEDURES)
  const templates: Template[] = []
  const versions: Version[] = []

  const makeVersion = (tpl: Template, no: number, status: Version['status'], layout: Version['layout'], sections: Omit<DcSection, 'id' | 'ordinal'>[], publishedAt: string | null, id = newId('dc-ver')): Version => ({
    id, templateId: tpl.id, versionNo: no, status, layout, clinicalReviewer: status === 'draft' ? null : DC_REVIEW.clinicalReviewer,
    legalReviewer: status === 'draft' ? null : DC_REVIEW.legalReviewer, approvedOn: publishedAt?.slice(0, 10) ?? null, publishedAt,
    publishedBy: publishedAt ? 'demo-admin' : null, contentHash: publishedAt ? `sha256:demo-${id}` : null, createdAt: publishedAt ?? '2026-12-12T09:00:00Z', updatedAt: publishedAt ?? '2026-12-12T09:00:00Z',
    sections: sections.map((s, i) => ({ ...clone(s), id: `${id}-s${i + 1}`, ordinal: i + 1 })),
  })

  for (const seed of DC_TEMPLATE_SEEDS) {
    const tpl: Template = {
      id: `dc-tpl-${seed.code.toLowerCase()}`, code: seed.code, kind: seed.kind, specialtyId: seed.specialty ? specialtyId(seed.specialty) : null,
      procedureId: seed.procedure ? procedureId(seed.procedure) : null, titleAr: seed.titleAr, titleEn: seed.titleEn,
      selectable: seed.selectable ?? seed.kind !== 'module', status: seed.status ?? 'active', currentVersionId: null, createdAt: '2026-11-15T09:00:00Z', updatedAt: '2026-12-10T09:00:00Z',
    }
    templates.push(tpl)
    seed.versions.forEach((v, i) => {
      const version = makeVersion(tpl, i + 1, v.status, 'side_by_side', v.sections, v.publishedAt ?? null, `${tpl.id}-v${i + 1}`)
      versions.push(version)
      if (v.status === 'published') tpl.currentVersionId = version.id
    })
  }

  const notFound = () => new ApiError('not_found', 'العنصر غير موجود.')
  const invalid = (fields: Record<string, string>) => new ApiError('validation_failed', 'تحقق من البيانات المدخلة.', { fields: Object.fromEntries(Object.entries(fields).map(([k, v]) => [k, [v]])) })
  const notDraft = () => new ApiError('version_not_draft', 'هذا الإصدار معتمد أو مؤرشف ولا يمكن تعديله. أنشئ إصدارًا جديدًا.')
  const retired = () => new ApiError('template_retired', 'هذا النموذج موقوف.')
  const find = <T extends { id: string }>(list: T[], id: string): T => list.find((x) => x.id === id) ?? (() => { throw notFound() })()
  const versionsOf = (templateId: string) => versions.filter((v) => v.templateId === templateId).sort((a, b) => a.versionNo - b.versionNo)
  const templateIdOf = (p: DcProcedure) => templates.filter((t) => t.procedureId === p.id).sort((a, b) => a.code.localeCompare(b.code))[0]?.id ?? null
  const procedureOut = (p: DcProcedure): DcProcedure => ({ ...clone(p), templateId: templateIdOf(p) })

  // LibraryPresenter::summary / adminTemplate / versionRow / adminVersionRow.
  const brief = (t: Template, shown: Version | null): DcTemplateBrief => ({
    id: t.id, code: t.code, kind: t.kind, specialtyId: t.specialtyId, procedureId: t.procedureId, titleAr: t.titleAr, titleEn: t.titleEn,
    currentVersionNo: shown?.versionNo ?? null, isDraft: !!shown && shown.id !== t.currentVersionId,
  })
  const admin = (t: Template): DcTemplateSummary => ({
    ...brief(t, t.currentVersionId ? find(versions, t.currentVersionId) : null),
    selectable: t.selectable, status: t.status, currentVersionId: t.currentVersionId, createdAt: t.createdAt, updatedAt: t.updatedAt,
  })
  const ref = (v: Version): DcVersionRef => ({ id: v.id, versionNo: v.versionNo, status: v.status, publishedAt: v.publishedAt })
  const row = ({ sections: _s, ...v }: Version): DcVersionRow => clone(v)
  const detail = (t: Template): DcTemplateDetail => ({ ...admin(t), versions: versionsOf(t.id).reverse().map((v) => ({ ...row(v), sectionsCount: v.sections.length })) })
  const full = (v: Version): DcVersion => ({ ...row(v), template: brief(find(templates, v.templateId), v), sections: clone([...v.sections].sort((a, b) => a.ordinal - b.ordinal)) })

  const addDraft = (t: Template, sections: Omit<DcSection, 'id' | 'ordinal'>[], layout: Version['layout']): Version => {
    const version = makeVersion(t, (versionsOf(t.id).at(-1)?.versionNo ?? 0) + 1, 'draft', layout, sections, null)
    version.createdAt = version.updatedAt = now()
    versions.push(version)
    t.updatedAt = now()
    return version
  }

  /** AdminTemplateController::checkTemplate. */
  const checkTemplate = (input: { code: string; kind: DcTemplateKind; titleAr: string; titleEn: string; selectable: boolean; procedureId: string | null; specialtyId: string | null }) => {
    const errors: Record<string, string> = {}
    const kindError = validateTemplateInput(input).kind
    if (kindError) errors.kind = kindError
    if (input.kind !== 'module' && specialties.find((s) => s.id === input.specialtyId)?.code === DC_MODULES_ONLY_SPECIALTY) errors.specialty_id = 'تخصص الأشعة للوحدات المشتركة فقط.'
    if (input.kind === 'module' && input.selectable) errors.selectable = 'الوحدة المشتركة لا تُختار منفردة.'
    if (input.kind === 'procedure' && !input.procedureId) errors.procedure_id = 'قالب الإجراء يحتاج الإجراء.'
    if (input.kind !== 'procedure' && input.procedureId) errors.procedure_id = 'قالب الإجراء وحده يرتبط بإجراء.'
    const proc = input.procedureId ? procedures.find((p) => p.id === input.procedureId) : null
    if (proc && input.specialtyId && proc.specialtyId !== input.specialtyId) errors.procedure_id = 'الإجراء يتبع تخصصًا آخر.'
    if (Object.keys(errors).length) throw invalid(errors)
  }

  // ---------- change proposals (§10) ----------
  const proposals: DcProposalDetail[] = DC_PROPOSAL_SEEDS.map((p) => {
    const tpl = templates.find((t) => t.code === p.template)!
    const base = versionsOf(tpl.id).find((v) => v.versionNo === p.baseVersionNo)!
    return {
      id: p.id, status: p.status, template: { id: tpl.id, code: tpl.code, titleAr: tpl.titleAr, titleEn: tpl.titleEn },
      baseVersion: { id: base.id, versionNo: base.versionNo }, consent: { id: `dc-rec-${p.consentNumber.toLowerCase()}`, number: p.consentNumber },
      doctor: { id: `dc-doc-${p.id}`, name: p.doctor }, clinic: { id: `dc-cl-${p.id}`, name: p.clinic }, note: p.note, blocksCount: p.blocks.length,
      submittedAt: p.submittedAt, decidedAt: p.decidedAt ?? null, decidedBy: p.decidedAt ? DC_DEMO_ADMIN : null, decisionNote: p.decisionNote ?? null,
      resultVersionId: p.resultVersionNo ? versionsOf(tpl.id).find((v) => v.versionNo === p.resultVersionNo)?.id ?? null : null,
      blocks: p.blocks.map((b) => {
        const section = b.ordinal ? base.sections.find((s) => s.ordinal === b.ordinal) : undefined
        return {
          key: b.key, sectionId: section?.id ?? null, sectionType: section?.sectionType ?? (b.change === 'added' ? 'general' : null), editPolicy: section?.editPolicy ?? null,
          change: b.change, originalAr: section?.bodyAr ?? '', originalEn: section?.bodyEn ?? '', proposedAr: b.proposedAr, proposedEn: b.proposedEn, reason: b.reason,
        }
      }),
    }
  })
  const proposalRow = ({ blocks: _b, ...p }: DcProposalDetail): DcProposalRow => clone(p)
  const decide = (id: string) => {
    const p = find(proposals, id)
    if (p.status !== 'pending') throw new ApiError('proposal_decided', 'اتُّخذ قرار في هذا الاقتراح من قبل.')
    return p
  }
  const decisionNote = (note: string | null) => {
    const text = note?.trim() ?? ''
    if (text.length > 500) throw invalid({ note: 'الملاحظة أطول من 500 حرف.' })
    return text || null
  }
  /** The new draft: the latest version's sections with the proposed blocks applied (matched by section, then ordinal). */
  const applyProposal = (p: DcProposalDetail, from: Version): Omit<DcSection, 'id' | 'ordinal'>[] => {
    const base = versions.find((v) => v.id === p.baseVersion?.id)
    let sections = from.sections.map((s) => ({ ...clone(s) }))
    const target = (sectionId: string | null) => {
      const ordinal = base?.sections.find((s) => s.id === sectionId)?.ordinal
      return sections.find((s) => s.id === sectionId) ?? sections.find((s) => s.ordinal === ordinal)
    }
    for (const b of p.blocks) {
      if (b.change === 'added') {
        const at = sections.findIndex((s) => ['patient_questions', 'patient_ack', 'doctor_ack', 'guardian'].includes(s.sectionType))
        const added = { id: '', ordinal: 0, sectionType: 'general' as const, condition: 'always' as const, dedupeKey: null, bodyAr: b.proposedAr, bodyEn: b.proposedEn, editPolicy: 'editable' as const, mandatory: false, reviewOnChange: false }
        sections.splice(at < 0 ? sections.length : at, 0, added)
      } else if (b.change === 'removed') {
        const s = target(b.sectionId)
        sections = sections.filter((x) => x !== s)
      } else {
        const s = target(b.sectionId)
        if (s) Object.assign(s, { bodyAr: b.proposedAr, bodyEn: b.proposedEn })
      }
    }
    return sections.map(({ id: _i, ordinal: _o, ...s }) => s)
  }

  return {
    async listSpecialties() {
      await wait()
      return clone([...specialties].sort((a, b) => a.ordinal - b.ordinal || a.code.localeCompare(b.code)))
    },
    async createSpecialty(input) {
      await wait()
      if (!DC_SPECIALTY_CODE.test(input.code)) throw invalid({ code: 'رمز التخصص بأحرف صغيرة.' })
      if (specialties.some((s) => s.code === input.code)) throw invalid({ code: 'هذا الرمز مستخدم.' })
      const row: DcSpecialty = { ...clone(input), ordinal: input.ordinal ?? 0, id: newId('dc-sp') }
      specialties.push(row)
      return clone(row)
    },
    async updateSpecialty(id, patch) {
      await wait()
      const row = find(specialties, id)
      if (patch.code !== undefined && (!DC_SPECIALTY_CODE.test(patch.code) || specialties.some((s) => s.code === patch.code && s.id !== id))) throw invalid({ code: 'الرمز غير صالح أو مستخدم.' })
      Object.assign(row, clone(patch))
      return clone(row)
    },
    async listProcedures(sid) {
      await wait()
      return procedures.filter((p) => !sid || p.specialtyId === sid).sort((a, b) => a.code.localeCompare(b.code)).map(procedureOut)
    },
    async createProcedure(input) {
      await wait()
      const sp = find(specialties, input.specialtyId)
      if (sp.code === DC_MODULES_ONLY_SPECIALTY) throw invalid({ specialty_id: 'تخصص الأشعة للوحدات المشتركة فقط.' })
      if (!DC_PROCEDURE_CODE.test(input.code) || procedures.some((p) => p.code === input.code)) throw invalid({ code: 'الرمز غير صالح أو مستخدم.' })
      const row: DcProcedure = { ...clone(input), id: newId('dc-pr'), templateId: null }
      procedures.push(row)
      return procedureOut(row)
    },
    async updateProcedure(id, patch) {
      await wait()
      const row = find(procedures, id)
      if (patch.code !== undefined && (!DC_PROCEDURE_CODE.test(patch.code) || procedures.some((p) => p.code === patch.code && p.id !== id))) throw invalid({ code: 'الرمز غير صالح أو مستخدم.' })
      if (patch.specialtyId && find(specialties, patch.specialtyId).code === DC_MODULES_ONLY_SPECIALTY) throw invalid({ specialty_id: 'تخصص الأشعة للوحدات المشتركة فقط.' })
      Object.assign(row, clone(patch))
      return procedureOut(row)
    },
    async listTemplates(f) {
      await wait()
      const q = f.q?.trim().toLowerCase()
      return templates
        .filter((t) => (!f.kind || t.kind === f.kind) && (!f.specialtyId || t.specialtyId === f.specialtyId) && (!f.status || t.status === f.status)
          && (!q || [t.code, t.titleAr, t.titleEn].some((s) => s.toLowerCase().includes(q))))
        .sort((a, b) => a.code.localeCompare(b.code))
        .map((t): DcTemplateRow => ({ ...admin(t), latestVersion: versionsOf(t.id).at(-1) ? ref(versionsOf(t.id).at(-1)!) : null }))
    },
    async createTemplate(input) {
      await wait()
      if (!DC_TEMPLATE_CODE.test(input.code)) throw invalid({ code: 'الرمز غير صالح.' })
      if (templates.some((t) => t.code === input.code)) throw invalid({ code: 'هذا الرمز مستخدم.' })
      const proc = input.procedureId ? find(procedures, input.procedureId) : null
      const specialty = input.specialtyId ?? proc?.specialtyId ?? null
      const selectable = input.selectable
      checkTemplate({ ...input, specialtyId: specialty })
      const tpl: Template = {
        id: newId('dc-tpl'), code: input.code, kind: input.kind, specialtyId: specialty, procedureId: proc?.id ?? null, titleAr: input.titleAr, titleEn: input.titleEn,
        selectable, status: 'active', currentVersionId: null, createdAt: now(), updatedAt: now(),
      }
      templates.push(tpl)
      addDraft(tpl, [], 'side_by_side')
      return detail(tpl)
    },
    async getTemplate(id) {
      await wait()
      return detail(find(templates, id))
    },
    async updateTemplate(id, patch) {
      await wait()
      const tpl = find(templates, id)
      const next = { ...tpl, ...Object.fromEntries(Object.entries(patch).filter(([, v]) => v !== undefined)) } as Template
      checkTemplate(next)
      Object.assign(tpl, next, { updatedAt: now() })
      return detail(tpl)
    },
    async retireTemplate(id) {
      await wait()
      const tpl = find(templates, id)
      Object.assign(tpl, { status: 'retired', updatedAt: now() })
      return detail(tpl)
    },
    async newDraftVersion(templateId) {
      await wait()
      const tpl = find(templates, templateId)
      if (tpl.status === 'retired') throw retired()
      const latest = versionsOf(templateId).at(-1)
      if (latest?.status === 'draft') throw new ApiError('version_draft_exists', 'يوجد إصدار مسودة لهذا النموذج بالفعل.', { version_id: latest.id })
      return full(addDraft(tpl, latest?.sections.map(({ id: _i, ordinal: _o, ...s }) => s) ?? [], latest?.layout ?? 'side_by_side'))
    },
    async getVersion(id) {
      await wait()
      return full(find(versions, id))
    },
    async saveSections(id, input) {
      await wait()
      const version = find(versions, id)
      if (version.status !== 'draft') throw notDraft()
      const kind = find(templates, version.templateId).kind
      const errors: Record<string, string> = {}
      const warnings: DcFieldWarning[] = []
      input.sections.forEach((s, i) => {
        for (const issue of sectionChecks(s, kind)) {
          const field = issue.lang ? `sections.${i}.body_${issue.lang}` : issue.code === 'dedupe_key_format' ? `sections.${i}.dedupe_key` : issue.severity === 'error' ? `sections.${i}.condition` : `sections.${i}`
          // Client-only checks (placeholder match) are not server warnings; everything else mirrors ContentRules.
          if (issue.code === 'placeholder_mismatch') continue
          if (issue.severity === 'error') errors[field] ??= issue.message
          else warnings.push({ field, message: issue.message })
        }
      })
      if (Object.keys(errors).length) throw invalid(errors)
      if (input.layout) version.layout = input.layout
      version.sections = input.sections.map((s, i) => ({ ...clone(s), id: newId(`${id}-s`), ordinal: i + 1, dedupeKey: s.dedupeKey?.trim() || null, bodyAr: s.bodyAr.trim(), bodyEn: s.bodyEn.trim() }))
      version.updatedAt = now()
      return { version: full(version), warnings }
    },
    async publishVersion(id, input) {
      await wait()
      const version = find(versions, id)
      if (version.status !== 'draft') throw notDraft()
      const missing = (['clinical_reviewer', 'legal_reviewer', 'approved_on'] as const).filter((f) => !String(input[({ clinical_reviewer: 'clinicalReviewer', legal_reviewer: 'legalReviewer', approved_on: 'approvedOn' } as const)[f]] ?? '').trim())
      if (missing.length) throw new ApiError('publish_requires_reviewers', 'الاعتماد يتطلب اسمي المراجعَين السريري والقانوني وتاريخ الاعتماد.', { missing })
      if (!/^\d{4}-\d{2}-\d{2}$/.test(input.approvedOn) || input.approvedOn > localIsoDate(new Date())) throw invalid({ approved_on: 'تاريخ الاعتماد لا يكون في المستقبل.' })
      const tpl = find(templates, version.templateId)
      if (tpl.status === 'retired') throw retired()
      if (!version.sections.length) throw new ApiError('version_empty', 'لا يمكن اعتماد إصدار بلا أقسام.')
      for (const v of versionsOf(tpl.id)) if (v.status === 'published') v.status = 'archived'
      Object.assign(version, {
        status: 'published', clinicalReviewer: input.clinicalReviewer.trim(), legalReviewer: input.legalReviewer.trim(), approvedOn: input.approvedOn,
        publishedAt: now(), publishedBy: 'demo-admin', contentHash: `sha256:demo-${version.id}`, updatedAt: now(),
      })
      Object.assign(tpl, { currentVersionId: version.id, updatedAt: now() })
      return full(version)
    },
    async importTemplate(text, dryRun) {
      await wait()
      const parsed = parseTemplateFile(text)
      const errors: DcImportIssue[] = [...parsed.errors]
      const warnings: DcImportIssue[] = [...parsed.warnings]
      const t = parsed.template
      let sid: string | null = null
      let pid: string | null = null
      const existing = t ? templates.find((x) => x.code === t.code) : undefined
      if (t) {
        const line = (key: string) => t.lines[key] ?? null
        if (t.specialtyCode) {
          const sp = specialties.find((s) => s.code === t.specialtyCode)
          if (!sp) errors.push({ line: line('specialty'), message: `التخصص «${t.specialtyCode}» غير موجود.` })
          else if (sp.code === DC_MODULES_ONLY_SPECIALTY && t.kind !== 'module') errors.push({ line: line('specialty'), message: 'تخصص الأشعة للوحدات المشتركة فقط.' })
          sid = sp?.id ?? null
        }
        if (t.procedureCode) {
          const proc = procedures.find((p) => p.code === t.procedureCode)
          if (!proc) errors.push({ line: line('procedure'), message: `الإجراء «${t.procedureCode}» غير موجود.` })
          else if (sid && proc.specialtyId !== sid) errors.push({ line: line('procedure'), message: `الإجراء «${t.procedureCode}» لا يتبع التخصص «${t.specialtyCode}».` })
          pid = proc?.id ?? null
        }
        if (existing) {
          const published = !!existing.currentVersionId || versionsOf(existing.id).some((v) => v.status !== 'draft')
          if (existing.kind !== t.kind) errors.push({ line: line('kind'), message: `لا يتغير نوع القالب «${t.code}».` })
          if (existing.status === 'retired') errors.push({ line: null, message: `القالب «${t.code}» موقوف ولا يُستورد إليه.` })
          if (published && (existing.specialtyId !== sid || existing.procedureId !== pid)) errors.push({ line: line('specialty'), message: 'لا يتغير تخصص قالب منشور أو إجراؤه.' })
          const latest = versionsOf(existing.id).at(-1)
          warnings.unshift({ line: null, message: latest?.status === 'draft' ? `تُستبدل أقسام المسودة v${latest.versionNo} من «${t.code}».` : `تُضاف مسودة جديدة إلى «${t.code}».` })
          if (published) warnings.unshift({ line: null, message: 'القالب منشور: تبقى عناوينه كما هي.' })
        }
      }
      if (errors.length || !t) throw new ApiError('template_import_invalid', 'ملف النموذج غير صالح.', { errors: errors.sort((a, b) => (a.line ?? 0) - (b.line ?? 0)), warnings })

      if (dryRun) return { templateId: existing?.id ?? null, versionId: null, code: t.code, dryRun: true, warnings }

      let tpl = existing
      if (!tpl) {
        tpl = { id: newId('dc-tpl'), code: t.code, kind: t.kind, specialtyId: sid, procedureId: pid, titleAr: t.titleAr, titleEn: t.titleEn, selectable: t.selectable, status: 'active', currentVersionId: null, createdAt: now(), updatedAt: now() }
        templates.push(tpl)
      } else if (!tpl.currentVersionId && !versionsOf(tpl.id).some((v) => v.status !== 'draft')) {
        Object.assign(tpl, { titleAr: t.titleAr, titleEn: t.titleEn, specialtyId: sid, procedureId: pid })
      }
      const sections = parsed.sections.map(({ id: _i, ordinal: _o, ...s }) => s)
      const latest = versionsOf(tpl.id).at(-1)
      let version: Version
      if (latest?.status === 'draft') {
        latest.layout = t.layout
        latest.sections = sections.map((s, i) => ({ ...s, id: newId(`${latest.id}-s`), ordinal: i + 1 }))
        latest.updatedAt = now()
        version = latest
      } else {
        version = addDraft(tpl, sections, t.layout)
      }
      return { templateId: tpl.id, versionId: version.id, code: t.code, dryRun: false, warnings }
    },
    async listProposals(status) {
      await wait()
      const rows = proposals.filter((p) => p.status === status)
      // The queue oldest first; decided proposals newest decision first.
      rows.sort((a, b) => status === 'pending' ? a.submittedAt.localeCompare(b.submittedAt) : (b.decidedAt ?? '').localeCompare(a.decidedAt ?? ''))
      return rows.map(proposalRow)
    },
    async getProposal(id) {
      await wait()
      return clone(find(proposals, id))
    },
    async acceptProposal(id, note) {
      await wait()
      const p = decide(id)
      const text = decisionNote(note)
      const tpl = find(templates, p.template.id)
      if (tpl.status === 'retired') throw retired()
      const latest = versionsOf(tpl.id).at(-1)
      if (latest?.status === 'draft') throw new ApiError('version_draft_exists', 'يوجد إصدار مسودة لهذا النموذج بالفعل.', { version_id: latest.id })
      const from = (tpl.currentVersionId ? versions.find((v) => v.id === tpl.currentVersionId) : latest) ?? latest
      const version = addDraft(tpl, from ? applyProposal(p, from) : [], from?.layout ?? 'side_by_side')
      Object.assign(p, { status: 'accepted', decidedAt: now(), decidedBy: DC_DEMO_ADMIN, decisionNote: text, resultVersionId: version.id })
      return { proposal: clone(p), version: { id: version.id, templateId: tpl.id, versionNo: version.versionNo, status: version.status } }
    },
    async rejectProposal(id, note) {
      await wait()
      const p = decide(id)
      const text = decisionNote(note)
      if (!text) throw invalid({ note: 'اكتب سبب الرفض.' })
      Object.assign(p, { status: 'rejected', decidedAt: now(), decidedBy: DC_DEMO_ADMIN, decisionNote: text })
      return clone(p)
    },
  }
}
