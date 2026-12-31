// Shapes of the Dental Consent template administration API (docs/dental-consent-api.md §5–6, under /api/v1/admin/dc),
// as apps/api/app/Modules/Consent/Library/LibraryPresenter.php and Http/Controllers/Admin/* return them.
// The API is snake_case; the dashboard works in camelCase like the rest of app/types (app/services/dc.ts converts).

export type DcTemplateKind = 'procedure' | 'general' | 'ga' | 'module' | 'withdrawal' | 'addendum'

/** Kinds the server never lets a doctor pick on their own (TemplateKind::neverSelectable): modules, and the
 * withdrawal and addendum templates the server picks after signing (contract §12.3). */
export const DC_NEVER_SELECTABLE: readonly DcTemplateKind[] = ['module', 'withdrawal', 'addendum']
export type DcTemplateStatus = 'active' | 'retired'
export type DcVersionStatus = 'draft' | 'published' | 'archived'
export type DcLayout = 'side_by_side' | 'sequential'
export type DcCondition = 'always' | 'local_anaesthesia' | 'radiography' | 'minor'
export type DcEditPolicy = 'locked' | 'editable' | 'addition_only' | 'deletion_restricted'
export type DcSectionType =
  | 'description' | 'objectives' | 'benefits' | 'risks' | 'alternatives' | 'refusal_consequences' | 'post_care'
  | 'local_anaesthesia' | 'radiography' | 'patient_questions' | 'patient_ack' | 'doctor_ack' | 'guardian' | 'general'

/** LibraryPresenter::specialty (admin). `code` is lower-case, e.g. `endodontics`. */
export interface DcSpecialty {
  id: string
  code: string
  nameAr: string
  nameEn: string
  ordinal: number
  active: boolean
}

/** LibraryPresenter::procedure (admin). `code` is upper-case, e.g. `ENDO-RCT`. */
export interface DcProcedure {
  id: string
  specialtyId: string
  code: string
  nameAr: string
  nameEn: string
  localAnaesthesiaDefault: boolean
  radiographyDefault: boolean
  /** The first template linked to the procedure (by code), if any. */
  templateId: string | null
  active: boolean
}

/** LibraryPresenter::versionRow: the short form of a version. */
export interface DcVersionRef {
  id: string
  versionNo: number
  status: DcVersionStatus
  publishedAt: string | null
}

/** LibraryPresenter::summary: a template as of the version shown (the current published one in the admin views). */
export interface DcTemplateBrief {
  id: string
  code: string
  kind: DcTemplateKind
  specialtyId: string | null
  procedureId: string | null
  titleAr: string
  titleEn: string
  /** Number of the published current version; null until the first publish. */
  currentVersionNo: number | null
  isDraft: boolean
}

/** LibraryPresenter::adminTemplate. */
export interface DcTemplateSummary extends DcTemplateBrief {
  selectable: boolean
  status: DcTemplateStatus
  currentVersionId: string | null
  createdAt: string | null
  updatedAt: string | null
}

/** A row of GET /templates: the admin template plus its newest version (a draft when one is open). */
export interface DcTemplateRow extends DcTemplateSummary {
  latestVersion: DcVersionRef | null
}

/** LibraryPresenter::adminVersionRow. */
export interface DcVersionRow extends DcVersionRef {
  templateId: string
  layout: DcLayout
  clinicalReviewer: string | null
  legalReviewer: string | null
  approvedOn: string | null
  publishedBy: string | null
  contentHash: string | null
  createdAt: string | null
  updatedAt: string | null
}

/** GET /templates/{id} (and create, update, retire): newest version first. */
export interface DcTemplateDetail extends DcTemplateSummary {
  versions: (DcVersionRow & { sectionsCount: number })[]
}

/** A section as stored (`id` present) or as sent in a PUT (no `id`). Body text uses the syntax of utils/dcBody.ts. */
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

/** GET /versions/{templateVersion}: the version, its template and its ordered sections. */
export interface DcVersion extends DcVersionRow {
  template: DcTemplateBrief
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

/** A warning of PUT /versions/{id}/sections (`meta.warnings`): `field` is `sections.{i}` or `sections.{i}.body_{ar|en}`. */
export interface DcFieldWarning { field: string; message: string }

/** One finding of an import; `line` is 1-based in the file. */
export interface DcImportIssue { line: number | null; message: string }

/** POST /import (201 when a new template was created, 200 otherwise). */
export interface DcImportResult { templateId: string | null; versionId: string | null; code: string | null; dryRun: boolean; warnings: DcImportIssue[] }

/** Template change proposals (docs/dental-consent-api.md §10, "Details settled while building"): blocks a doctor
 *  customised, sent for the library. One proposal covers one template; the consent itself is not shown to the admin. */
export type DcProposalStatus = 'pending' | 'accepted' | 'rejected'

/** A row of GET /proposals (TemplateProposals::summary). */
export interface DcProposalRow {
  id: string
  status: DcProposalStatus
  template: { id: string; code: string; titleAr: string; titleEn: string }
  /** The template version the consent was composed from (where the original text comes from). */
  baseVersion: { id: string; versionNo: number } | null
  /** The doctor who submitted it. */
  doctor: { id: string; name: string }
  /** The doctor's note sent with the proposal. */
  note: string | null
  /** One item per block and language that changed. */
  itemsCount: number
  submittedAt: string
  decidedAt: string | null
  decidedBy: { id: string; name: string } | null
  decisionNote: string | null
  /** The draft version an accepted proposal created. */
  resultVersionId: string | null
}

/** One changed block in one language: the template text and the doctor's text in template form (placeholders intact). */
export interface DcProposalItem {
  blockKey: string
  sectionId: string | null
  sectionOrdinal: number
  sectionType: DcSectionType
  lang: 'ar' | 'en'
  originalText: string
  proposedText: string
  /** The server's word diff; null when it sent none (the page then computes it). */
  diff: { op: 'equal' | 'insert' | 'delete'; text: string }[] | null
}

/** GET /proposals/{id} (TemplateProposals::detail). */
export interface DcProposalDetail extends DcProposalRow { items: DcProposalItem[] }

/** A library content error the new draft has (`meta.content_problems`); `field` is `sections.{i}.body_{ar|en}`. */
export interface DcContentProblem { field: string; code: string; message: string }

/** POST /proposals/{id}/accept: the decided proposal (its `resultVersionId` is the new draft) and the draft's content errors. */
export interface DcProposalAcceptResult { proposal: DcProposalDetail; contentProblems: DcContentProblem[] }

export interface DcAdminApi {
  listSpecialties(): Promise<DcSpecialty[]>
  createSpecialty(input: Omit<DcSpecialty, 'id' | 'ordinal'> & { ordinal?: number }): Promise<DcSpecialty>
  updateSpecialty(id: string, patch: Partial<Omit<DcSpecialty, 'id'>>): Promise<DcSpecialty>
  listProcedures(specialtyId?: string | null): Promise<DcProcedure[]>
  createProcedure(input: Omit<DcProcedure, 'id' | 'templateId'>): Promise<DcProcedure>
  updateProcedure(id: string, patch: Partial<Omit<DcProcedure, 'id' | 'templateId'>>): Promise<DcProcedure>
  listTemplates(filters: DcTemplateFilters): Promise<DcTemplateRow[]>
  /** Creates the template and its empty draft version 1. A module is never selectable (422 `selectable` otherwise). */
  createTemplate(input: DcTemplateInput): Promise<DcTemplateDetail>
  getTemplate(id: string): Promise<DcTemplateDetail>
  updateTemplate(id: string, patch: Partial<Pick<DcTemplateInput, 'titleAr' | 'titleEn' | 'selectable'>>): Promise<DcTemplateDetail>
  /** Hides the template from selection; versions and signed records are untouched. */
  retireTemplate(id: string): Promise<DcTemplateDetail>
  /** A new draft copied from the latest version; 409 `version_draft_exists` (details.version_id) or `template_retired`. */
  newDraftVersion(templateId: string): Promise<DcVersion>
  getVersion(id: string): Promise<DcVersion>
  /** Replaces the whole ordered section list of a draft: 409 `version_not_draft`, 422 `validation_failed` with `sections.{i}.*` fields. */
  saveSections(id: string, input: { layout?: DcLayout; sections: DcSection[] }): Promise<{ version: DcVersion; warnings: DcFieldWarning[] }>
  /** 422 `publish_requires_reviewers` (details.missing), 422 `version_empty`, 409 `version_not_draft` or `template_retired`. */
  publishVersion(id: string, input: DcPublishInput): Promise<DcVersion>
  /** 422 `template_import_invalid` with `details.errors` and `details.warnings` (DcImportIssue[]) when the file doesn't validate. */
  importTemplate(text: string, dryRun: boolean): Promise<DcImportResult>
  listProposals(status: DcProposalStatus): Promise<DcProposalRow[]>
  getProposal(id: string): Promise<DcProposalDetail>
  /**
   * A new draft copied from the template's latest version with the proposed text; nothing is published. 409
   * `version_draft_exists` (details.version_id), `template_retired`, `proposal_outdated` (details.block_key: no section
   * with the same ordinal and type; no draft is left) or `proposal_not_pending` (details.status).
   */
  acceptProposal(id: string, note: string | null): Promise<DcProposalAcceptResult>
  /** The server takes an optional note (≤ 500); the portal asks for one. 409 `proposal_not_pending`. */
  rejectProposal(id: string, note: string | null): Promise<DcProposalDetail>
}
