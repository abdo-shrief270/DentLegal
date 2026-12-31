// «اتفاقية عدم الإفصاح» in the portal (docs/nda-api.md): versions written by the admin, one draft at a time, and the
// dentists' acceptances.

export type NdaStatus = 'draft' | 'current' | 'superseded'

export interface NdaVersionRow {
  id: string
  version: number
  title: string
  bodyAr: string
  bodyEn: string | null
  /** Set when published: the hash of the exact text dentists accept. */
  contentSha256: string | null
  publishedAt: string | null
  status: NdaStatus
  acceptancesCount: number
  createdByName: string | null
  publishedByName: string | null
  createdAt: string | null
  updatedAt: string | null
}

export interface NdaOverview {
  versions: NdaVersionRow[]
  /** Active dentists, for «x of y accepted». */
  dentistsCount: number
}

export interface NdaDraftInput {
  title: string
  bodyAr: string
  bodyEn: string | null
}

export interface NdaAcceptanceRow {
  id: number
  version: number
  ndaVersionId: string
  contentSha256: string
  /** Server time, ISO UTC. */
  acceptedAt: string
  dentistId: string
  dentistName: string | null
  signerName: string | null
  ip: string | null
  userAgent: string | null
  appVersion: string | null
  platform: string | null
}

export interface NdaAcceptanceFilters {
  versionId?: string | null
  q?: string | null
}

export interface NdaApi {
  versions(): Promise<NdaOverview>
  createDraft(input: NdaDraftInput): Promise<NdaVersionRow>
  updateDraft(id: string, input: NdaDraftInput): Promise<NdaVersionRow>
  deleteDraft(id: string): Promise<void>
  /** The draft becomes the current version; every dentist has to accept it again. */
  publish(id: string): Promise<NdaVersionRow>
  acceptances(filters?: NdaAcceptanceFilters): Promise<NdaAcceptanceRow[]>
}
