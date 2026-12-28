// Shapes of the lawyer/admin API (PROJECT1_PLAN.md §3.2 and §4.2).
// Hand-written while the backend does not exist; later generated from the OpenAPI spec (openapi-typescript).

export type Role = 'lawyer' | 'admin'
export type RiskLevel = 'low' | 'medium' | 'high'
export type CaseType = 'complaint' | 'official_notice' | 'sharia_board' | 'preventive'
export type ClaimType = 'compensation' | 'disciplinary' | 'unknown'
export type CaseStatus = 'draft' | 'analyzing' | 'ai_ready' | 'lawyer_review' | 'approved' | 'failed'

/** The admin roles (backend Role enum); every one of them has `role: 'admin'` in the session. */
export type AdminRole = 'super_admin' | 'content_admin' | 'support_admin' | 'finance_admin' | 'auditor'

/** Admin permissions (backend AdminPermission): the dashboard shows pages by them, the API checks them on every route. */
export type AdminPermission =
  | 'admin.access'
  | 'admin.team.manage'
  | 'admin.settings.manage'
  | 'admin.security.view'
  | 'admin.audit.view'
  | 'admin.ai_log.view'
  | 'admin.knowledge.manage'
  | 'admin.consent_library.manage'
  | 'admin.nda.manage'
  | 'admin.accounts.view'
  | 'admin.accounts.manage'
  | 'admin.clinics.view'
  | 'admin.clinics.manage'
  | 'admin.feedback.view'
  | 'admin.feedback.manage'
  | 'admin.credits.view'
  | 'admin.credits.manage'
  | 'admin.ai_spend.view'
  | 'admin.ai_spend.manage'

export interface SessionUser {
  id: string
  name: string
  email: string
  role: Role
  initials: string
  subtitle: string
  /** Admins only (null for lawyers). */
  adminRole?: AdminRole | null
  /** Admin permissions; empty for lawyers. */
  permissions?: AdminPermission[]
}

// ---------- lawyer ----------

export type ReviewTab = 'unclaimed' | 'mine' | 'approved'

// general and statement: older drafts; the rest is one format per case stage (the settlement has none).
export type ResponseType = 'general' | 'statement' | Exclude<CaseStage, 'settlement'>

// A stage within one case (backend CaseStage): a later stage is its own reviewed draft on the same file.
export type CaseStage =
  | 'report_statement'
  | 'investigation_statement'
  | 'settlement'
  | 'court_memo'
  | 'conviction_appeal'
  | 'conviction_supreme_court'
  | 'violation_objection'
  | 'discipline_appeal'
  | 'discipline_supreme_court'
  | 'insurance_claim'

export interface CaseStageItem {
  no: number
  code: string
  stage: CaseStage | null
  status: string
  current: boolean
}

export interface ReviewListItem {
  draftId: string
  caseCode: string
  title: string
  caseType: CaseType
  responseType: ResponseType
  stage?: CaseStage | null
  dentistName: string
  risk: RiskLevel
  positionStrength: number
  submittedAt: string
  claimedBy: string | null
  claimedAt: string | null
  approvedAt: string | null
  status: 'in_review' | 'approved'
  flagsCount: number
}

export interface CitationRef {
  ref: string // S1..Sn (knowledge source) or D1..Dn (case document)
  quote: string
  verified: boolean
  reason?: 'ref_not_in_context' | 'quote_mismatch' | 'article_mismatch'
}

export interface DraftParagraph {
  id: string
  text: string
  legalClaim: boolean
  citations: CitationRef[]
}

export interface DraftSection {
  // Per response type (ai-svc RESPONSE_SECTIONS), e.g. general: facts, defenses, requests; statement (إفادة): facts,
  // treatment, complaint_response, documents; an appeal: judgment_summary, objection_grounds, requests.
  kind:
    | 'facts'
    | 'defenses'
    | 'requests'
    | 'treatment'
    | 'complaint_response'
    | 'documents'
    | 'investigation_answers'
    | 'judgment_summary'
    | 'objection_grounds'
    | 'violation_summary'
    | 'decision_summary'
    | 'grievance_grounds'
    | 'coverage'
  heading: string
  paragraphs: DraftParagraph[]
}

export interface DraftContent {
  title: string
  addressee: string
  salutation: string
  intro: DraftParagraph
  sections: DraftSection[]
  closing: string
  attachments: string[]
}

export interface DraftVersion {
  id: string
  no: number
  authorType: 'ai' | 'lawyer' | 'dentist' // dentist: filled the draft's «(…)» gaps before review
  authorName: string
  createdAt: string
  note: string | null
  locked: boolean
  content: DraftContent
}

export interface RetrievedSource {
  ref: string // S1..
  chunkId: number
  law: string
  label: string // «المادة 27» / «اللائحة 40/1»
  title: string
  text: string
  score: number // reranker score 0..1
}

export interface CaseDocumentRef {
  ref: string // D1..
  documentId: string
  name: string
  kind: string
  pages: number
  sizeLabel: string
  lowQuality: boolean
  maskedText: string
}

export interface QualityCheck {
  ok: boolean
  text: string
}

export interface InternalNote {
  id: string
  author: string
  createdAt: string
  text: string
}

export interface ReviewDetail {
  draftId: string
  caseCode: string
  title: string
  caseType: CaseType
  responseType: ResponseType
  stage?: CaseStage | null
  stages?: CaseStageItem[]
  claimType: ClaimType
  authority: string
  complaintNo: string
  procedure: string
  procedureDate: string
  patientCode: string
  factsMasked: string
  dentist: { name: string; specialty: string; city: string }
  risk: RiskLevel
  positionStrength: number
  status: 'in_review' | 'approved'
  claimedBy: string | null
  approvedAt: string | null
  approvedBy: string | null
  versions: DraftVersion[]
  sources: RetrievedSource[]
  documents: CaseDocumentRef[]
  checks: QualityCheck[]
  notes: InternalNote[]
}

export interface CitationSample {
  id: string
  caseCode: string
  route: 'consult' | 'analysis' | 'draft'
  claim: string
  quote: string
  sourceLabel: string
  sourceText: string
  verdict: 'correct' | 'incorrect' | null
  note: string
}

// ---------- admin ----------

export type UserStatus = 'invited' | 'active' | 'disabled'

export interface DentistRow {
  id: string
  name: string
  phone: string
  specialty: string
  city: string
  status: UserStatus
  joinedAt: string
  lastActiveAt: string | null
  cases: number
  consultations: number
  /** AI credits (1 credit = $0.01); null for an invitation not yet accepted or a dentist who hasn't used the app yet. */
  credits?: CreditSummary | null
}

/** A dentist's AI credits, in credits (1 credit = $0.01 of Claude usage). The allowance is one-time; add-ons come on top. */
export interface CreditSummary {
  allowance: number
  allowanceUsed: number
  allowanceRemaining: number
  addons: number
  addonsUsed: number
  addonsRemaining: number
  /** Reserved by requests still running. */
  held: number
  balance: number
  available: number
  used: number
}

export interface CreditBalance extends CreditSummary {
  creditUsd: number
  /** What one request reserves while it runs. */
  holds: { consult: number; case: number }
}

export type CreditOperation = 'consult' | 'analysis' | 'draft'

export interface TokenCounts { input: number; output: number; cacheRead: number; cacheWrite: number }

/** One Claude call inside a usage line. */
export interface CreditCall {
  runType: string
  status: string
  inputTokens: number
  outputTokens: number
  cacheReadTokens: number
  cacheWriteTokens: number
  costUsd: number
  cost: number
  createdAt: string | null
}

/** A line of a dentist's credit history. */
export interface CreditLine {
  id: string
  type: 'allowance' | 'addon' | 'usage'
  createdAt: string
  /** Change to the balance: positive for grants, negative for usage, 0 for a waived request. */
  amount: number
  fromAllowance: number
  fromAddons: number
  balanceAfter: number
  note: string | null
  operation?: CreditOperation
  outcome?: string
  /** Failed or refused: the cost is recorded but not charged. */
  waived?: boolean
  cost?: number
  costUsd?: number
  caseId?: string | null
  consultationMessageId?: string | null
  tokens?: TokenCounts
  calls?: CreditCall[]
  packName?: string | null
  priceSar?: number | null
  actor?: string | null
}

export interface DentistDetail {
  id: string
  name: string
  phone: string | null
  email: string | null
  status: UserStatus
  specialty: string | null
  city: string | null
  facilityName: string | null
  scfhsLicenseNo: string | null
  joinedAt: string
  lastActiveAt: string | null
  cases: number
  consultations: number
  credits: CreditBalance
  usage: { requests: number; cost: number; costUsd: number; waived: number; tokens: TokenCounts }
}

export interface DentistProfilePatch {
  name?: string
  phone?: string
  email?: string | null
  specialty?: string | null
  city?: string | null
  facilityName?: string | null
  scfhsLicenseNo?: string | null
}

/** An add-on pack admins grant to dentists who paid outside the app (the price is for reference). */
/** One use of Claude and the model + effort an admin picked for it (applies from the next request). */
export type AiUse = 'consult' | 'case_followup' | 'case_analysis' | 'case_draft' | 'kb_transcribe'
export type AiEffort = 'low' | 'medium' | 'high' | 'xhigh' | 'max'

export interface AiUseSetting {
  use: AiUse
  model: string
  effort: AiEffort
  customised: boolean
  updatedAt: string | null
  updatedBy: string | null
  defaultModel: string
  defaultEffort: AiEffort
}

/** USD per million tokens (display only; ai-svc charges at its own copy of the prices). */
export interface AiModelOption {
  id: string
  label: string
  input: number
  output: number
  cacheRead: number
}

export interface AiSettings {
  uses: AiUseSetting[]
  models: AiModelOption[]
  efforts: AiEffort[]
}

export interface AddonPack {
  id: string
  name: string
  credits: number
  priceSar: number | null
  description: string | null
  active: boolean
  timesGranted?: number
}

/**
 * A new invitation's secret, shown to the admin once (only its hash is stored): a dentist's activation code with a
 * ready-to-send message, or a lawyer's one-time link. The admin sends it by hand (WhatsApp).
 */
export interface InviteDelivery {
  inviteCode?: string
  inviteMessage?: string
  inviteUrl?: string
}

export interface LawyerRow {
  id: string
  name: string
  initials: string
  email: string
  firm: string
  licenseNo: string
  status: UserStatus
  inReview: number
  approvedThisMonth: number
  avgReviewHours: number | null
}

export type SourceVersionStatus = 'uploaded' | 'processing' | 'review' | 'active' | 'archived' | 'failed'
export type ExtractionMethod = 'auto' | 'text_layer' | 'ocr' | 'llm_transcription' | 'cards'
export type SourceType = 'law' | 'regulation' | 'job_description' | 'guideline' | 'judicial_reasoning'

export interface SourceVersion {
  id: string
  sourceId: string
  versionLabel: string
  edition: string
  effectiveFrom: string | null
  fileName: string
  extractionMethod: ExtractionMethod
  status: SourceVersionStatus
  chunkCount: number
  publishedAt: string | null
  updatedAt: string
  /** Why indexing failed (`code: message`), only for failed versions. */
  error?: string | null
  /** Written by ai-svc while indexing; only for processing versions. */
  progress?: IndexingProgress | null
}

export interface IndexingProgress {
  stage: 'pages' | 'batch' | 'embedding' | 'saving'
  done: number
  total: number
}

export interface KnowledgeSource {
  id: string
  code: string
  title: string
  type: SourceType
  versions: SourceVersion[]
}

export interface KnowledgeChunk {
  id: number
  chunkKey: string
  chunkType: 'article' | 'regulation' | 'definition' | 'section' | 'form' | 'card'
  articleNo: number | null
  paragraphRef: string | null
  pages: string
  tokens: number
  text: string
}

export type RatingTarget = 'consultation_message' | 'analysis' | 'draft_version'

export interface RatingRow {
  id: string
  createdAt: string
  dentistName: string
  targetType: RatingTarget
  targetLabel: string
  targetExcerpt: string
  useful: boolean
  comment: string | null
  /** The AI run behind the rated item («سجل الذكاء الاصطناعي»); null for a lawyer's own version. */
  aiRunId: string | null
}

export type FeedbackStatus = 'new' | 'seen' | 'done'

export interface FeedbackRow {
  id: string
  createdAt: string
  dentistName: string
  category: 'bug' | 'suggestion' | 'other'
  message: string
  screen: string
  appVersion: string
  platform: 'ios' | 'android'
  status: FeedbackStatus
}

export interface StatsOverview {
  range: '7d' | '30d'
  activeDentists: number
  invitedDentists: number
  questionsAnswered: number
  refusalRate: number
  casesCreated: number
  draftsGenerated: number
  draftsApproved: number
  usefulRate: { overall: number; consult: number; analysis: number; draft: number }
  uploadToDraftMinutes: { p50: number; p90: number }
  citationValidity: number
  aiCostUsd: number
  daily: { day: string; questions: number; cases: number }[]
}

/** One Claude call from `ai_runs` (metadata only; no prompt or output text is stored). */
export interface AiRunRow {
  id: string
  createdAt: string
  runType: string
  status: string
  caseCode: string | null
  subjectType: string | null
  promptVersion: string | null
  modelRequested: string | null
  modelServed: string | null
  effort: string | null
  inferenceGeo: string | null
  fallbackUsed: boolean
  stopReason: string | null
  refusalCategory: string | null
  errorCode: string | null
  inputTokens: number
  outputTokens: number
  cacheReadTokens: number
  costUsd: number
  latencyMs: number | null
  citationValidity: number | null
  repaired: boolean
  sources: number
  requestId: string | null
}

export interface AiRunSummary {
  runs: number
  shown: number
  costUsd: number
  inputTokens: number
  outputTokens: number
  cacheReadTokens: number
  latencyP50Ms: number | null
  latencyP90Ms: number | null
  citationValidity: number | null
  fallbacks: number
  errors: number
  runTypes: string[]
}

export interface AiRunFilters { id?: string; runType?: string; problems?: boolean; from?: string; to?: string }

// --- AI costs, spend limit, review times, eval questions (admin) ----------------------------------------------------

export type InsightRange = '7d' | '30d' | '90d'

export interface SpendLimit {
  dailyLimitUsd: number
  defaultLimitUsd: number
  todayUsd: number
  usedShare: number | null
  /** How many addresses get the alert email (AI_HEALTH_RECIPIENTS). */
  recipients: number
  updatedAt: string | null
  updatedBy: string | null
}

export interface CostGroup { key: string; runs: number; costUsd: number; avgCostUsd: number; outputTokens: number }

export interface AiCosts {
  range: InsightRange
  totalUsd: number
  runs: number
  avgPerDayUsd: number
  tokens: { input: number; output: number; cacheRead: number; cacheWrite: number }
  cacheHitRate: number | null
  daily: { day: string; costUsd: number }[]
  byUse: CostGroup[]
  byModel: CostGroup[]
  topDentists: { id: string; name: string; runs: number; costUsd: number }[]
  spendLimit: SpendLimit
}

export interface ReviewTimes {
  range: InsightRange
  approved: number
  hoursToClaim: { p50: number | null; p90: number | null }
  hoursToApprove: { p50: number | null; p90: number | null }
  queue: { waiting: number; inReview: number; oldestWaitingHours: number | null }
  lawyers: { id: string; name: string; approved: number; reviewHoursP50: number | null; totalHoursP50: number | null }[]
}

export interface EvalGold { source: string; article?: number; paragraph?: string }

export interface EvalCandidate {
  id: string
  ratingId: string | null
  topic: string
  question: string
  answerable: boolean
  gold: EvalGold[]
  notes: string | null
  createdAt: string
}

export type EvalCandidateInput = Omit<EvalCandidate, 'id' | 'createdAt'>

// --- Evals and load tests from the dashboard (admin) ----------------------------------------------------------------

export type EvalRoute = 'retrieve' | 'consult' | 'case' | 'pii'
export type JobStatus = 'queued' | 'running' | 'succeeded' | 'failed'

export interface EvalSet { name: string; kind: 'consult' | 'case' | 'pii'; verified: boolean; items: number; routes: EvalRoute[] }

/** `waiting`: a batch run whose turn hasn't come; `canceled`: a waiting run the admin canceled. */
export type EvalRunStatus = JobStatus | 'waiting' | 'canceled'

export interface EvalRunRow {
  id: string
  /** Runs started together (several model/effort settings) share a batch and run one after another. */
  batchId: string | null
  batchPosition: number | null
  dataset: string
  route: EvalRoute
  model: string | null
  effort: string | null
  status: EvalRunStatus
  itemsTotal: number
  itemsDone: number
  passed: number | null
  skipped: number | null
  costUsd: number
  estimatedCostUsd: number | null
  maxCostUsd: number | null
  verified: boolean
  /** Metric name → value as ai-svc computed it (keys stay as written, e.g. `recall@8`). */
  metrics: Record<string, number | null> | null
  error: string | null
  createdAt: string
  startedAt: string | null
  finishedAt: string | null
}

export interface EvalItemResult { id: string; ok: boolean; detail: string; data: Record<string, unknown> }

export interface EvalRunDetail extends EvalRunRow { items: EvalItemResult[]; notes: string[]; report: string | null }

export interface EvalTarget { target: number; higherIsBetter: boolean }

export interface EvalOverview {
  runs: EvalRunRow[]
  sets: EvalSet[]
  targets: Record<string, EvalTarget>
  tolerance: number
  aiUnavailable: boolean
  models: { id: string; label: string }[]
  efforts: string[]
  defaults: { consult: { model: string; effort: string }; case: { model: string; effort: string } }
  spend: SpendLimit
}

export interface EvalEstimate { perItemUsd: number; basis: 'last_eval' | 'live_use' | 'target'; estimatedCostUsd: number; suggestedCapUsd: number }

export interface EvalRunInput { dataset: string; route: EvalRoute; limit: number | null; model?: string; effort?: string; maxCostUsd?: number }

export interface EvalBatchConfig { model: string; effort: string; maxCostUsd: number }

export interface EvalBatchInput { dataset: string; route: 'consult' | 'case'; limit: number | null; configs: EvalBatchConfig[] }

/** One metric across several runs; index 0 is the baseline. `worse`: worse than the baseline beyond the tolerance. */
export interface EvalMultiMetric { metric: string; target: number | null; higherIsBetter: boolean | null; judged: boolean; values: (number | null)[]; worse: boolean[] }

export interface EvalMultiComparison {
  runs: EvalRunRow[]
  metrics: EvalMultiMetric[]
  /** One per run after the baseline, in the same order. */
  verdicts: { id: string; regressions: string[]; isWorse: boolean; costRatio: number | null }[]
}

export interface EvalCompareRow { metric: string; a: number | null; b: number | null; change: number | null; target: number | null; higherIsBetter: boolean | null; judged: boolean; worse: boolean }

export interface EvalComparison { a: EvalRunRow; b: EvalRunRow; rows: EvalCompareRow[]; regressions: string[]; bIsWorse: boolean; costRatio: number | null }

export interface LoadTestParams { dentists: number; workers: number; requests: number; credits: number }

export interface LoadTestRun {
  id: string
  status: JobStatus
  params: LoadTestParams
  summary: { sent: number; answered: number; replayed: number; exhausted: number; errors: number; rps: number; p50Ms: number | null; p95Ms: number | null; p99Ms: number | null; seconds: number } | null
  checks: { name: string; pass: boolean }[]
  passed: boolean | null
  error: string | null
  output?: string | null
  createdAt: string
  startedAt: string | null
  finishedAt: string | null
}

export interface LoadTestOverview { runs: LoadTestRun[]; defaults: LoadTestParams; limits: Record<keyof LoadTestParams, [number, number]>; database: string }
