// The operations the dashboard needs from the backend (PROJECT1_PLAN.md §4.2).
// Two implementations: the in-browser fake API (app/mocks/api.ts) and the Laravel client (app/services/http.ts).
import type {
  AdminRole, AiCosts, AiRunFilters, AiRunRow, AiRunSummary, EvalCandidate, EvalBatchInput, EvalCandidateInput, EvalComparison, EvalEstimate, EvalMultiComparison, EvalOverview, EvalRunDetail, EvalRunInput, EvalRunRow, LoadTestOverview, LoadTestParams, LoadTestRun, InsightRange, InviteDelivery, ReviewTimes, SpendLimit,
  AddonPack, AiEffort, AiSettings, AiUse, AiUseSetting, CitationSample, CreditLine, CreditSummary, DentistDetail, DentistProfilePatch, DentistRow, DraftContent, FeedbackRow, FeedbackStatus, InternalNote, KnowledgeChunk, KnowledgeSource,
  LawyerRow, RatingRow, ReviewDetail, ReviewListItem, ReviewTab, Role, SessionUser, SourceType, SourceVersion, StatsOverview,
} from './api'
import type { DcAdminApi } from './dc'
import type { DcOversightApi } from './dcOversight'
import type { NdaApi } from './nda'
import type { TeamApi } from './team'
import type { SecurityApi } from './security'

/** GET /invitations/{token}; admin invitations also carry the admin role (`role` stays `admin`). */
export interface InviteInfo { name: string; email: string; role: Role; admin_role?: AdminRole | null; admin_role_label?: string | null }
export interface TwoFactorSetup { secret: string; otpauthUrl: string; recoveryCodes: string[] }

export interface DashboardApi {
  auth: {
    login(email: string, password: string): Promise<{ twoFactorRequired: boolean }>
    twoFactorChallenge(input: { code?: string; recoveryCode?: string }): Promise<SessionUser>
    currentUser(): Promise<SessionUser | null>
    logout(): Promise<void>
    getInvite(token: string): Promise<InviteInfo>
    acceptInvite(token: string, password: string): Promise<TwoFactorSetup>
    confirmTwoFactor(code: string): Promise<SessionUser>
  }
  lawyer: {
    listReviews(tab: ReviewTab): Promise<ReviewListItem[]>
    counts(): Promise<Record<ReviewTab, number>>
    claim(draftId: string): Promise<void>
    getReview(draftId: string): Promise<ReviewDetail>
    saveVersion(draftId: string, content: DraftContent, note: string): Promise<ReviewDetail>
    addNote(draftId: string, text: string): Promise<InternalNote>
    approve(draftId: string): Promise<ReviewDetail>
    documentViewUrl(documentId: string): Promise<{ url: string; expiresAt: string }>
    listCitationSamples(): Promise<CitationSample[]>
    setVerdict(id: string, verdict: 'correct' | 'incorrect', note: string): Promise<CitationSample>
  }
  admin: {
    stats(range: '7d' | '30d'): Promise<StatsOverview>
    listDentists(): Promise<DentistRow[]>
    inviteDentist(input: { name: string; phone: string; email?: string; specialty: string; city: string }): Promise<{ row: DentistRow; delivery: InviteDelivery }>
    listLawyers(): Promise<LawyerRow[]>
    inviteLawyer(input: { name: string; email: string; licenseNo: string; firm: string }): Promise<{ row: LawyerRow; delivery: InviteDelivery }>
    resendInvite(userId: string): Promise<InviteDelivery>
    /** «رمز دخول جديد»: a new activation code for a dentist who forgot their password. */
    issueAccessCode(userId: string): Promise<InviteDelivery>
    setActive(userId: string, active: boolean): Promise<void>
    getDentist(id: string): Promise<DentistDetail>
    updateDentist(id: string, patch: DentistProfilePatch): Promise<DentistDetail>
    /** Sets the one-time allowance (credits already used stay used). */
    setAllowance(id: string, credits: number, note: string): Promise<{ line: CreditLine; credits: CreditSummary }>
    /** A pack (its credits and reference price) or a custom amount. */
    grantAddon(id: string, input: { packId?: string; credits?: number; priceSar?: number | null; note: string }): Promise<{ line: CreditLine; credits: CreditSummary }>
    creditHistory(id: string, filter: { type?: CreditLine['type']; cursor?: string | null }): Promise<{ rows: CreditLine[]; nextCursor: string | null }>
    aiSettings(): Promise<AiSettings>
    updateAiSetting(use: AiUse, input: { model: string; effort: AiEffort }): Promise<Pick<AiUseSetting, 'use' | 'model' | 'effort' | 'customised' | 'updatedAt' | 'updatedBy'>>
    listAddonPacks(): Promise<AddonPack[]>
    createAddonPack(input: { name: string; credits: number; priceSar: number | null; description: string | null }): Promise<AddonPack>
    updateAddonPack(id: string, patch: Partial<Omit<AddonPack, 'id' | 'timesGranted'>>): Promise<AddonPack>
    listSources(): Promise<KnowledgeSource[]>
    getVersion(versionId: string): Promise<{ source: KnowledgeSource; version: SourceVersion }>
    listChunks(versionId: string): Promise<KnowledgeChunk[]>
    uploadVersion(input: { sourceId: string | null; newSourceTitle: string; newSourceType?: SourceType; edition: string; effectiveFrom: string | null; fileName: string; extractionMethod: SourceVersion['extractionMethod']; file?: File | null }): Promise<SourceVersion>
    publishVersion(versionId: string): Promise<void>
    archiveVersion(versionId: string): Promise<void>
    reindexVersion(versionId: string): Promise<void>
    /** Only versions that were never published; the source goes too when it has no other version. */
    deleteVersion(versionId: string): Promise<void>
    listRatings(): Promise<RatingRow[]>
    listFeedback(): Promise<FeedbackRow[]>
    setFeedbackStatus(id: string, status: FeedbackStatus): Promise<void>
    listAiRuns(filters: AiRunFilters): Promise<{ rows: AiRunRow[]; summary: AiRunSummary }>
    aiCosts(range: InsightRange): Promise<AiCosts>
    spendLimit(): Promise<SpendLimit>
    setSpendLimit(dailyLimitUsd: number): Promise<SpendLimit>
    reviewTimes(range: InsightRange): Promise<ReviewTimes>
    listEvalCandidates(): Promise<EvalCandidate[]>
    createEvalCandidate(input: EvalCandidateInput): Promise<EvalCandidate>
    deleteEvalCandidate(id: string): Promise<void>
    /** The candidates as YAML for tests/eval/datasets (feedback_v1.yaml). */
    exportEvalCandidates(): Promise<string>
    evals(): Promise<EvalOverview>
    evalRun(id: string): Promise<EvalRunDetail>
    estimateEval(route: 'consult' | 'case', model: string, items: number): Promise<EvalEstimate>
    startEval(input: EvalRunInput): Promise<EvalRunRow>
    compareEvals(a: string, b: string): Promise<EvalComparison>
    /** Several model/effort settings over the same questions, run one after another. */
    startEvalBatch(input: EvalBatchInput): Promise<EvalRunRow[]>
    /** Cancels the batch's runs that haven't started. */
    cancelEvalBatch(batchId: string): Promise<{ canceled: number }>
    /** 2–6 finished runs of one set and route; the first is the baseline. */
    compareManyEvals(ids: string[]): Promise<EvalMultiComparison>
    loadTests(): Promise<LoadTestOverview>
    loadTest(id: string): Promise<LoadTestRun>
    startLoadTest(params: Partial<LoadTestParams>): Promise<LoadTestRun>
  }
  /** Dental Consent template library (/api/v1/admin/dc, docs/dental-consent-api.md §6). */
  dc: DcAdminApi
  /** Dental Consent oversight: counts, clinics, the consent event trail, settings (docs/dental-consent-api.md §12.5). */
  dcOversight: DcOversightApi
  /** «اتفاقية عدم الإفصاح»: versions, publish, acceptances (/api/v1/admin/nda, docs/nda-api.md). */
  nda: NdaApi
  /** «المشرفون والصلاحيات»: admin accounts and roles (/api/v1/admin/team, super admins). */
  team: TeamApi
  /** «الأمان والمراقبة»: security events, counts and the deep health snapshot (/api/v1/admin/security). */
  security: SecurityApi
}

export class ApiError extends Error {
  /** `details` is the error envelope's `details` (e.g. `fields` for validation_failed, `errors` for an import). */
  constructor(public readonly code: string, message: string, public readonly details: Record<string, unknown> = {}) {
    super(message)
  }
}
