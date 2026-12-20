// Dental Consent portal oversight (docs/dental-consent-api.md §12.5): counts, clinics, the consent event trail and the
// read-only settings. Counts and ids only; nothing here names or identifies a patient.

export type DcConsentStatus = 'draft' | 'awaiting_patient_review' | 'awaiting_signature' | 'awaiting_doctor_finalization' | 'declined' | 'signed' | 'withdrawn' | 'superseded'
export type DcFileKind = 'final_pdf' | 'signature' | 'json_export' | 'logo' | 'logo_snapshot' | 'exam_sheet'

export interface DcStorageCount { files: number; bytes: number }

export interface DcOverview {
  clinics: number
  doctors: number
  staff: number
  /** Every status the server knows, zeros included; keys are the API's status values. */
  consentsByStatus: Record<string, number>
  signedLast30Days: number
  pendingProposals: number
  storage: DcStorageCount & { byKind: Record<string, DcStorageCount> }
}

export interface DcClinicRow {
  id: string
  nameAr: string
  nameEn: string | null
  city: string | null
  status: string
  isDemo: boolean
  membersCount: number
  doctorsCount: number
  consentsCount: number
  storageBytes: number
  createdAt: string | null
}

export interface DcAuditRow {
  id: number
  consentNumber: string
  clinicName: string
  clinicNameEn: string | null
  event: string
  actor: { id: string | null; name: string | null; role: string | null } | null
  occurredAt: string
  /** As the server stores it: ids, codes and counts, snake_case keys. */
  metadata: Record<string, unknown>
}

export interface DcAuditFilters {
  consentNumber?: string | null
  events?: string[]
  /** Calendar days, YYYY-MM-DD, inclusive (Riyadh time). */
  from?: string | null
  to?: string | null
}

export interface DcChainResult {
  consentNumber: string
  clinicName: string
  ok: boolean
  /** Events stored for the consent. */
  events: number
  /** Events verified before the first break (all of them when ok). */
  checked: number
  firstBreakId: number | null
  /** `first_event_not_created`, `prev_hash_mismatch`, `hash_mismatch`, `no_events`, or null when ok. */
  reason: string | null
}

export interface DcOversightSettings {
  signatureProvider: { id: string; configured: boolean }
  docgen: { reachable: boolean; status: string | null; version: string | null; components: { tesseract: string | null; weasyprint: string | null } }
  retention: { examSheet: string }
}

export interface DcPage<T> { rows: T[]; nextCursor: string | null }

export interface DcOversightApi {
  overview(): Promise<DcOverview>
  listClinics(q: string, cursor?: string | null): Promise<DcPage<DcClinicRow>>
  /** Marks a clinic as a demo clinic (draft templates, watermarked documents) or not; answers the saved value. */
  setClinicDemo(id: string, isDemo: boolean): Promise<boolean>
  listAudit(filters: DcAuditFilters, cursor?: string | null): Promise<DcPage<DcAuditRow>>
  /** 404 `not_found` for an unknown number. */
  checkChain(consentNumber: string): Promise<DcChainResult>
  settings(): Promise<DcOversightSettings>
}
