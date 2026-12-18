// Shapes of the Dental Consent template administration API (docs/dental-consent-api.md §5–6, under /api/v1/admin/dc).
// The API is snake_case; the dashboard works in camelCase like the rest of app/types (app/services/dc.ts converts).

export type DcTemplateKind = 'procedure' | 'general' | 'ga' | 'module'
export type DcTemplateStatus = 'active' | 'retired'
export type DcVersionStatus = 'draft' | 'published' | 'archived'
export type DcLayout = 'side_by_side' | 'sequential'
export type DcCondition = 'always' | 'local_anaesthesia' | 'radiography' | 'minor'
export type DcEditPolicy = 'locked' | 'editable' | 'addition_only' | 'deletion_restricted'
export type DcSectionType =
  | 'description' | 'objectives' | 'benefits' | 'risks' | 'alternatives' | 'refusal_consequences' | 'post_care'
  | 'local_anaesthesia' | 'radiography' | 'patient_questions' | 'patient_ack' | 'doctor_ack' | 'guardian' | 'general'

export interface DcSpecialty {
  id: string
  code: string
  nameAr: string
  nameEn: string
  ordinal: number
  active: boolean
}

export interface DcProcedure {
  id: string
  specialtyId: string
  code: string
  nameAr: string
  nameEn: string
  localAnaesthesiaDefault: boolean
  radiographyDefault: boolean
  active: boolean
  /** The procedure's template, when one exists. */
  templateId?: string | null
}

export interface DcTemplateSummary {
  id: string
  code: string
  kind: DcTemplateKind
  specialtyId: string | null
  procedureId: string | null
  titleAr: string
  titleEn: string
  selectable: boolean
  status: DcTemplateStatus
  /** Number of the published current version; null until the first publish. */
  currentVersionNo: number | null
  /** A draft version exists (the portal offers «تحرير المسودة» instead of «إصدار مسودة جديد»). */
  hasDraft?: boolean
  updatedAt?: string
}

export interface DcVersionRow {
  id: string
  versionNo: number
  status: DcVersionStatus
  layout?: DcLayout
  clinicalReviewer?: string | null
  legalReviewer?: string | null
  approvedOn?: string | null
  publishedAt: string | null
  createdAt?: string
}

export interface DcTemplateDetail extends DcTemplateSummary {
  currentVersionId: string | null
  versions: DcVersionRow[]
}

/** A section as stored (`id` present) or as sent in a PUT (no `id`). Body text uses the minimal syntax of utils/dcBody.ts. */
export interface DcSection {
  id?: string
  ordinal: number
  sectionType: DcSectionType
  condition: DcCondition
  dedupeKey: string | null
  bodyAr: string
  bodyEn: string
  editPolicy: DcEditPolicy
  mandatory: boolean
  reviewOnChange: boolean
}

export interface DcVersion extends DcVersionRow {
  templateId: string
  layout: DcLayout
  sections: DcSection[]
}

export interface DcTemplateFilters { kind?: DcTemplateKind | null; specialtyId?: string | null; status?: DcTemplateStatus | null; q?: string | null }

export interface DcTemplateInput {
  code: string
  kind: DcTemplateKind
  specialtyId: string | null
  procedureId: string | null
  titleAr: string
  titleEn: string
  selectable: boolean
}

export interface DcPublishInput { clinicalReviewer: string; legalReviewer: string; approvedOn: string }

/** One finding of an import dry run; `line` is 1-based in the pasted text, null when it concerns the whole file. */
export interface DcImportIssue { line: number | null; message: string }

export interface DcImportResult { templateId: string | null; versionId: string | null; warnings: DcImportIssue[] }

export interface DcAdminApi {
  listSpecialties(): Promise<DcSpecialty[]>
  createSpecialty(input: Omit<DcSpecialty, 'id'>): Promise<DcSpecialty>
  updateSpecialty(id: string, patch: Partial<Omit<DcSpecialty, 'id'>>): Promise<DcSpecialty>
  listProcedures(specialtyId?: string | null): Promise<DcProcedure[]>
  createProcedure(input: Omit<DcProcedure, 'id' | 'templateId'>): Promise<DcProcedure>
  updateProcedure(id: string, patch: Partial<Omit<DcProcedure, 'id' | 'templateId'>>): Promise<DcProcedure>
  listTemplates(filters: DcTemplateFilters): Promise<DcTemplateSummary[]>
  /** Creates the template and its draft version 1. A module is never selectable (the server enforces it too). */
  createTemplate(input: DcTemplateInput): Promise<DcTemplateDetail>
  getTemplate(id: string): Promise<DcTemplateDetail>
  updateTemplate(id: string, patch: Partial<Pick<DcTemplateInput, 'titleAr' | 'titleEn' | 'selectable'>>): Promise<DcTemplateDetail>
  /** Hides the template from selection; signed records are untouched. */
  retireTemplate(id: string): Promise<DcTemplateDetail>
  /** A new draft copied from the latest version. */
  newDraftVersion(templateId: string): Promise<DcVersion>
  getVersion(id: string): Promise<DcVersion>
  /** Replaces the whole ordered section list of a draft (409 `version_not_draft` otherwise). */
  saveSections(id: string, input: { layout?: DcLayout; sections: DcSection[] }): Promise<DcVersion>
  publishVersion(id: string, input: DcPublishInput): Promise<DcVersion>
  /** Throws ApiError `template_import_invalid` with `details.errors: DcImportIssue[]` when the file doesn't validate. */
  importTemplate(text: string, dryRun: boolean): Promise<DcImportResult>
}
