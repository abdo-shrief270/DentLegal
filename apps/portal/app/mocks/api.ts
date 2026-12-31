// In-browser fake backend with synthetic data, used while the Laravel API is being built
// (runtimeConfig.public.mockApi = true). It keeps state in memory, so changes last until the page reloads.
import type { DashboardApi } from '~/types/client'
import { ApiError } from '~/types/client'
import type { EvalCandidate, SpendLimit, AddonPack, AiRunRow, AiSettings, AiRunSummary, CreditLine, CreditSummary, DentistDetail, DentistRow, InviteDelivery, KnowledgeSource, LawyerRow, ReviewDetail, ReviewListItem, SessionUser, SourceVersion } from '~/types/api'
import {
  ADDON_PACKS, AI_RUNS, AI_SETTINGS, buildChunks, buildCostDays, COST_SHARES, EVAL_CANDIDATES, REVIEW_TIMES, buildCreditHistory, buildDaily, buildReviews, CITATION_SAMPLES, DEMO_2FA_CODE, DEMO_INVITES, DEMO_NOW, DEMO_USERS, DENTISTS, FEEDBACK,
  KNOWLEDGE, LAWYERS, RATINGS,
} from './data'
import { createEvalMocks } from './evals'
import { createDcMocks } from './dc'
import { createDcOversightMocks } from './dcOversight'
import { createNdaMocks } from './nda'
import { createTeamMocks } from './team'
import { createSecurityMocks } from './security'

const SESSION_KEY = 'dl-mock-session'

// Synthetic activation code and message, the same shape as the API's (app/Modules/Admin/Support/IssuedInvitation.php).
function demoCode(name: string): InviteDelivery {
  const code = 'DEMO-2026'
  return { inviteCode: code, inviteMessage: `مرحبًا ${name}،\nتمت دعوتك إلى تطبيق DentLegal.\n1. حمّل التطبيق.\n2. اختر «لديّ رمز تفعيل» وأدخل رقم جوالك والرمز: ${code}\n3. اختر كلمة مرور.` }
}
const LATENCY_MS = 250

const wait = (ms = LATENCY_MS) => new Promise<void>((resolve) => setTimeout(resolve, ms))
// Values from the pages can be Vue reactive proxies, which structuredClone rejects; the data is plain JSON, as over HTTP.
const clone = <T>(value: T): T => (value === undefined ? value : JSON.parse(JSON.stringify(value)) as T)

const ISO = /^\d{4}-\d{2}-\d{2}(T\d{2}:\d{2}(:\d{2}(\.\d+)?)?([+-]\d{2}:\d{2}|Z)?)?$/

/** The demo data is written around DEMO_NOW; shift every date so the demo always looks current. */
function shiftDates<T>(value: T, offsetMs: number): T {
  if (typeof value === 'string' && ISO.test(value)) {
    const shifted = new Date(new Date(value).getTime() + offsetMs).toISOString()
    return (value.length === 10 ? shifted.slice(0, 10) : shifted) as T
  }
  if (Array.isArray(value)) return value.map((v) => shiftDates(v, offsetMs)) as T
  if (value && typeof value === 'object') {
    return Object.fromEntries(Object.entries(value).map(([k, v]) => [k, shiftDates(v, offsetMs)])) as T
  }
  return value
}

function readSession(): { userId: string | null; pendingUserId: string | null } {
  try {
    return JSON.parse(sessionStorage.getItem(SESSION_KEY) ?? '') as { userId: string | null; pendingUserId: string | null }
  } catch {
    return { userId: null, pendingUserId: null }
  }
}

function writeSession(value: { userId: string | null; pendingUserId: string | null }) {
  try {
    sessionStorage.setItem(SESSION_KEY, JSON.stringify(value))
  } catch {
    // Private mode or blocked storage: the session simply won't survive a reload.
  }
}

export function createMockApi(): DashboardApi {
  const offset = Date.now() - new Date(DEMO_NOW).getTime()
  const users: SessionUser[] = clone(DEMO_USERS)
  const reviews: ReviewDetail[] = shiftDates(buildReviews(), offset)
  const samples = clone(CITATION_SAMPLES)
  const dentists: DentistRow[] = shiftDates(clone(DENTISTS), offset)
  const lawyers: LawyerRow[] = clone(LAWYERS)
  const sources: KnowledgeSource[] = shiftDates(clone(KNOWLEDGE), offset)
  const ratings = shiftDates(clone(RATINGS), offset)
  const feedback = shiftDates(clone(FEEDBACK), offset)
  const packs: AddonPack[] = clone(ADDON_PACKS)
  const aiSettings: AiSettings = clone(AI_SETTINGS)
  const evalCandidates: EvalCandidate[] = shiftDates(clone(EVAL_CANDIDATES), offset)
  const spend: SpendLimit = { dailyLimitUsd: 20, defaultLimitUsd: 20, todayUsd: 3.84, usedShare: 0.192, recipients: 2, updatedAt: null, updatedBy: null }
  const evals = createEvalMocks(spend, () => evalCandidates.length, offset, wait)
  // Per-dentist profile extras and credit history, built on first view.
  const extras = new Map<string, { email: string | null; facilityName: string | null; scfhsLicenseNo: string | null; lines: CreditLine[] }>()
  const DEFAULT_ALLOWANCE = 1000
  const extra = (id: string) => {
    let e = extras.get(id)
    if (!e) {
      const row = dentists.find((d) => d.id === id)
      const lines = row && row.status !== 'invited' ? shiftDates(buildCreditHistory(id, DEFAULT_ALLOWANCE), offset) : []
      e = { email: null, facilityName: row ? `عيادة ${row.city}` : null, scfhsLicenseNo: null, lines }
      extras.set(id, e)
    }
    return e
  }
  const summary = (lines: CreditLine[]): CreditSummary => {
    const r = (n: number) => +n.toFixed(2)
    const allowance = lines.filter((l) => l.type === 'allowance').reduce((s, l) => s + l.amount, 0)
    const addons = lines.filter((l) => l.type === 'addon').reduce((s, l) => s + l.amount, 0)
    const usage = lines.filter((l) => l.type === 'usage' && !l.waived)
    const allowanceUsed = usage.reduce((s, l) => s + l.fromAllowance, 0)
    const addonsUsed = usage.reduce((s, l) => s + l.fromAddons, 0)
    const balance = Math.max(0, allowance - allowanceUsed) + Math.max(0, addons - addonsUsed)
    return {
      allowance: r(allowance), allowanceUsed: r(allowanceUsed), allowanceRemaining: r(Math.max(0, allowance - allowanceUsed)),
      addons: r(addons), addonsUsed: r(addonsUsed), addonsRemaining: r(Math.max(0, addons - addonsUsed)),
      held: 0, balance: r(balance), available: r(balance), used: r(allowanceUsed + addonsUsed),
    }
  }
  const detail = (id: string): DentistDetail => {
    const row = dentists.find((d) => d.id === id)
    if (!row || row.status === 'invited') throw new ApiError('not_found', 'لم يتم العثور على الطبيب.')
    const e = extra(id)
    const usage = e.lines.filter((l) => l.type === 'usage')
    const sum = (k: 'input' | 'output' | 'cacheRead' | 'cacheWrite') => usage.reduce((s, l) => s + (l.tokens?.[k] ?? 0), 0)
    const cost = +usage.reduce((s, l) => s + (l.cost ?? 0), 0).toFixed(2)
    return clone({
      id, name: row.name, phone: row.phone, email: e.email, status: row.status, specialty: row.specialty, city: row.city,
      facilityName: e.facilityName, scfhsLicenseNo: e.scfhsLicenseNo, joinedAt: row.joinedAt, lastActiveAt: row.lastActiveAt,
      cases: row.cases, consultations: row.consultations,
      credits: { ...summary(e.lines), creditUsd: 0.01, holds: { consult: 75, case: 400 } },
      usage: {
        requests: usage.length, cost, costUsd: +(cost / 100).toFixed(4), waived: +usage.filter((l) => l.waived).reduce((s, l) => s + (l.cost ?? 0), 0).toFixed(2),
        tokens: { input: sum('input'), output: sum('output'), cacheRead: sum('cacheRead'), cacheWrite: sum('cacheWrite') },
      },
    })
  }
  const grantLine = (id: string, line: Omit<CreditLine, 'id' | 'createdAt' | 'balanceAfter' | 'actor'>): { line: CreditLine; credits: CreditSummary } => {
    const e = extra(id)
    const full: CreditLine = { ...line, id: `${id}-g${e.lines.length}`, createdAt: now(), balanceAfter: 0, actor: me().name }
    e.lines.unshift(full)
    const credits = summary(e.lines)
    full.balanceAfter = credits.balance
    return { line: clone(full), credits }
  }
  let session = readSession()
  let inviteUser: SessionUser | null = null

  const me = (): SessionUser => {
    const user = users.find((u) => u.id === session.userId)
    if (!user) throw new ApiError('unauthenticated', 'انتهت الجلسة. سجّل الدخول من جديد.')
    return user
  }
  const findReview = (draftId: string): ReviewDetail => {
    const review = reviews.find((r) => r.draftId === draftId)
    if (!review) throw new ApiError('not_found', 'لم يتم العثور على المسودة.')
    return review
  }
  const toListItem = (r: ReviewDetail): ReviewListItem => ({
    draftId: r.draftId, caseCode: r.caseCode, title: r.title, caseType: r.caseType, responseType: r.responseType, dentistName: r.dentist.name, risk: r.risk,
    positionStrength: r.positionStrength, submittedAt: r.versions[0]!.createdAt, claimedBy: r.claimedBy,
    claimedAt: r.claimedBy ? r.versions[0]!.createdAt : null, approvedAt: r.approvedAt, status: r.status,
    flagsCount: r.checks.filter((c) => !c.ok).length,
  })
  const findVersion = (versionId: string): { source: KnowledgeSource; version: SourceVersion } => {
    for (const source of sources) {
      const version = source.versions.find((v) => v.id === versionId)
      if (version) return { source, version }
    }
    throw new ApiError('not_found', 'لم يتم العثور على الإصدار.')
  }
  const now = () => new Date().toISOString()

  return {
    auth: {
      async login(email, password) {
        await wait()
        const user = users.find((u) => u.email.toLowerCase() === email.trim().toLowerCase())
        if (!user || password.length < 8) throw new ApiError('invalid_credentials', 'البريد الإلكتروني أو كلمة المرور غير صحيحة.')
        session = { userId: null, pendingUserId: user.id }
        writeSession(session)
        return { twoFactorRequired: true }
      },
      async twoFactorChallenge({ code, recoveryCode }) {
        await wait()
        const user = users.find((u) => u.id === session.pendingUserId)
        if (!user) throw new ApiError('unauthenticated', 'ابدأ بتسجيل الدخول أولًا.')
        const ok = code ? code === DEMO_2FA_CODE : (recoveryCode ?? '').trim().length >= 10
        if (!ok) throw new ApiError('invalid_code', 'رمز التحقق غير صحيح.')
        session = { userId: user.id, pendingUserId: null }
        writeSession(session)
        return clone(user)
      },
      async currentUser() {
        await wait(50)
        return users.find((u) => u.id === session.userId) ?? null
      },
      async logout() {
        await wait(100)
        session = { userId: null, pendingUserId: null }
        writeSession(session)
      },
      async getInvite(token) {
        await wait()
        const invite = DEMO_INVITES[token]
        if (!invite) throw new ApiError('invitation_invalid', 'رابط الدعوة غير صالح أو منتهي الصلاحية.')
        return clone(invite)
      },
      async acceptInvite(token, password) {
        await wait()
        const invite = DEMO_INVITES[token]
        if (!invite) throw new ApiError('invitation_invalid', 'رابط الدعوة غير صالح أو منتهي الصلاحية.')
        if (password.length < 10) throw new ApiError('weak_password', 'كلمة المرور قصيرة.')
        inviteUser = { id: 'L-15', name: invite.name, email: invite.email, role: invite.role, initials: 'عد', subtitle: 'محامٍ مراجِع' }
        return {
          secret: 'JBSW Y3DP EHPK 3PXP',
          otpauthUrl: `otpauth://totp/DentLegal:${invite.email}?secret=JBSWY3DPEHPK3PXP&issuer=DentLegal`,
          recoveryCodes: ['7KQ2-M9XD-4TPA', 'H3VB-8NC2-QW6E', 'R5ZL-2YTU-9PFK', 'C8DM-6JHA-3XNQ', 'W4GE-7SRB-1KVZ', 'P2NT-5LQC-8MYD'],
        }
      },
      async confirmTwoFactor(code) {
        await wait()
        if (code !== DEMO_2FA_CODE || !inviteUser) throw new ApiError('invalid_code', 'رمز التحقق غير صحيح.')
        users.push(inviteUser)
        session = { userId: inviteUser.id, pendingUserId: null }
        writeSession(session)
        return clone(inviteUser)
      },
    },

    lawyer: {
      async listReviews(tab) {
        await wait()
        const userId = me().id
        const rows = reviews.filter((r) =>
          tab === 'unclaimed' ? r.status === 'in_review' && !r.claimedBy
            : tab === 'mine' ? r.status === 'in_review' && r.claimedBy === userId
              : r.status === 'approved')
        return rows.map(toListItem).sort((a, b) => a.submittedAt.localeCompare(b.submittedAt))
      },
      async counts() {
        await wait(80)
        const userId = me().id
        return {
          unclaimed: reviews.filter((r) => r.status === 'in_review' && !r.claimedBy).length,
          mine: reviews.filter((r) => r.status === 'in_review' && r.claimedBy === userId).length,
          approved: reviews.filter((r) => r.status === 'approved').length,
        }
      },
      async claim(draftId) {
        await wait()
        const review = findReview(draftId)
        if (review.claimedBy) throw new ApiError('already_claimed', 'استلم محامٍ آخر هذه القضية.')
        review.claimedBy = me().id
      },
      async getReview(draftId) {
        await wait()
        const review = findReview(draftId)
        if (review.claimedBy && review.claimedBy !== me().id) throw new ApiError('not_found', 'لم يتم العثور على المسودة.')
        return clone(review)
      },
      async saveVersion(draftId, content, note) {
        await wait()
        const review = findReview(draftId)
        if (review.status === 'approved') throw new ApiError('invalid_state', 'الإصدار المعتمد مقفل.')
        const no = review.versions.length + 1
        review.versions.push({ id: `v${no}`, no, authorType: 'lawyer', authorName: me().name, createdAt: now(), note: note || null, locked: false, content: clone(content) })
        return clone(review)
      },
      async addNote(draftId, text) {
        await wait()
        const note = { id: `n${Date.now()}`, author: me().name, createdAt: now(), text }
        findReview(draftId).notes.push(note)
        return clone(note)
      },
      async approve(draftId) {
        await wait(500)
        const review = findReview(draftId)
        review.status = 'approved'
        review.approvedAt = now()
        review.approvedBy = me().name
        review.versions[review.versions.length - 1]!.locked = true
        return clone(review)
      },
      async documentViewUrl(documentId) {
        await wait()
        return { url: `#document-${documentId}`, expiresAt: new Date(Date.now() + 5 * 60_000).toISOString() }
      },
      async listCitationSamples() {
        await wait()
        return clone(samples)
      },
      async setVerdict(id, verdict, note) {
        await wait(150)
        const sample = samples.find((s) => s.id === id)
        if (!sample) throw new ApiError('not_found', 'لم يتم العثور على العنصر.')
        sample.verdict = verdict
        sample.note = note
        return clone(sample)
      },
    },

    admin: {
      async stats(range) {
        await wait()
        const days = range === '7d' ? 7 : 30
        const daily = shiftDates(buildDaily(days), offset)
        const questions = daily.reduce((sum, d) => sum + d.questions, 0)
        const cases = daily.reduce((sum, d) => sum + d.cases, 0)
        return {
          range, activeDentists: range === '7d' ? 6 : 8, invitedDentists: dentists.length,
          questionsAnswered: questions, refusalRate: 0.07, casesCreated: cases, draftsGenerated: cases,
          draftsApproved: Math.max(0, cases - 2),
          usefulRate: { overall: 0.84, consult: 0.86, analysis: 0.83, draft: 0.79 },
          uploadToDraftMinutes: { p50: 4.6, p90: 7.8 }, citationValidity: 0.982, aiCostUsd: range === '7d' ? 11.4 : 41.8, daily,
        }
      },
      async listDentists() {
        await wait()
        return clone(dentists.map((d) => ({ ...d, credits: d.status === 'invited' ? null : summary(extra(d.id).lines) })))
      },
      async inviteDentist(input) {
        await wait()
        if (dentists.some((d) => d.phone === input.phone)) throw new ApiError('duplicate', 'هذا الرقم مدعو مسبقًا.')
        const { email: _email, ...fields } = input
        const row: DentistRow = { id: `D-${1200 + dentists.length}`, ...fields, status: 'invited', joinedAt: now().slice(0, 10), lastActiveAt: null, cases: 0, consultations: 0 }
        dentists.unshift(row)
        return { row: clone(row), delivery: demoCode(row.name) }
      },
      async listLawyers() {
        await wait()
        return clone(lawyers)
      },
      async inviteLawyer(input) {
        await wait()
        const initials = input.name.replace(/^أ\.\s*/, '').split(' ').map((w) => w.replace(/^ال/, '')[0] ?? '').join('').slice(0, 2)
        const row: LawyerRow = { id: `L-${20 + lawyers.length}`, ...input, initials, status: 'invited', inReview: 0, approvedThisMonth: 0, avgReviewHours: null }
        lawyers.push(row)
        return { row: clone(row), delivery: { inviteUrl: `${location.origin}/invite/${'demo'.padEnd(48, 'x')}` } }
      },
      async resendInvite(userId) {
        await wait()
        const dentist = dentists.find((d) => d.id === userId)
        return dentist ? demoCode(dentist.name) : { inviteUrl: `${location.origin}/invite/${'demo'.padEnd(48, 'y')}` }
      },
      async issueAccessCode(userId) {
        await wait()
        return demoCode(dentists.find((d) => d.id === userId)?.name ?? '')
      },
      async setActive(userId, active) {
        await wait()
        const row = dentists.find((d) => d.id === userId) ?? lawyers.find((l) => l.id === userId)
        if (row) row.status = active ? 'active' : 'disabled'
      },
      async getDentist(id) {
        await wait()
        return detail(id)
      },
      async updateDentist(id, patch) {
        await wait()
        const row = dentists.find((d) => d.id === id)
        if (!row) throw new ApiError('not_found', 'لم يتم العثور على الطبيب.')
        const e = extra(id)
        if (patch.phone !== undefined) {
          const phone = `+966${patch.phone.replace(/\D/g, '').replace(/^(966|0)/, '')}`
          if (!/^\+9665\d{8}$/.test(phone)) throw new ApiError('validation_failed', 'رقم الجوال غير صحيح.')
          if (dentists.some((d) => d.id !== id && d.phone === phone)) throw new ApiError('validation_failed', 'رقم الجوال مستخدم في حساب آخر.')
          row.phone = phone
        }
        if (patch.name !== undefined) row.name = patch.name
        if (patch.specialty !== undefined) row.specialty = patch.specialty ?? ''
        if (patch.city !== undefined) row.city = patch.city ?? ''
        if (patch.email !== undefined) e.email = patch.email
        if (patch.facilityName !== undefined) e.facilityName = patch.facilityName
        if (patch.scfhsLicenseNo !== undefined) e.scfhsLicenseNo = patch.scfhsLicenseNo
        return detail(id)
      },
      async setAllowance(id, credits, note) {
        await wait()
        // Like the API: the line's amount is the change to the allowance (credits already used stay used).
        const current = summary(extra(id).lines)
        return grantLine(id, { type: 'allowance', amount: +(credits - current.allowance).toFixed(2), fromAllowance: 0, fromAddons: 0, note: note || null, priceSar: null })
      },
      async grantAddon(id, input) {
        await wait()
        const pack = input.packId ? packs.find((p) => p.id === input.packId && p.active) : undefined
        if (input.packId && !pack) throw new ApiError('not_found', 'الباقة غير متاحة.')
        const credits = input.credits ?? pack?.credits ?? 0
        if (pack) pack.timesGranted = (pack.timesGranted ?? 0) + 1
        return grantLine(id, { type: 'addon', amount: credits, fromAllowance: 0, fromAddons: 0, note: input.note || null, packName: pack?.name ?? null, priceSar: input.priceSar ?? pack?.priceSar ?? null })
      },
      async creditHistory(id, filter) {
        await wait()
        const rows = extra(id).lines.filter((l) => !filter.type || l.type === filter.type)
        return { rows: clone(rows), nextCursor: null }
      },
      async aiSettings() {
        await wait()
        return clone(aiSettings)
      },
      async updateAiSetting(use, input) {
        await wait()
        const row = aiSettings.uses.find((u) => u.use === use)
        if (!row) throw new ApiError('not_found', 'الاستخدام غير معروف.')
        if (!aiSettings.models.some((m) => m.id === input.model) || !aiSettings.efforts.includes(input.effort)) throw new ApiError('validation_failed', 'النموذج أو مستوى الجهد غير متاح.')
        Object.assign(row, input, { customised: true, updatedAt: new Date().toISOString(), updatedBy: 'admin' })
        return { use, model: row.model, effort: row.effort, customised: true, updatedAt: row.updatedAt, updatedBy: row.updatedBy }
      },
      async listAddonPacks() {
        await wait()
        return clone(packs)
      },
      async createAddonPack(input) {
        await wait()
        const pack: AddonPack = { id: `P-${packs.length + 1}`, ...input, active: true, timesGranted: 0 }
        packs.push(pack)
        return clone(pack)
      },
      async updateAddonPack(id, patch) {
        await wait()
        const pack = packs.find((p) => p.id === id)
        if (!pack) throw new ApiError('not_found', 'الباقة غير موجودة.')
        Object.assign(pack, patch)
        return clone(pack)
      },
      async listSources() {
        await wait()
        return clone(sources)
      },
      async getVersion(versionId) {
        await wait()
        return clone(findVersion(versionId))
      },
      async listChunks(versionId) {
        await wait()
        findVersion(versionId)
        return buildChunks(versionId)
      },
      async uploadVersion(input) {
        await wait(400)
        let source = sources.find((s) => s.id === input.sourceId)
        if (!source) {
          source = { id: `src-${Date.now()}`, code: 'NEW', title: input.newSourceTitle, type: input.newSourceType ?? 'regulation', versions: [] }
          sources.push(source)
        }
        const version: SourceVersion = {
          id: `ver-${Date.now()}`, sourceId: source.id, versionLabel: `v${source.versions.length + 1}`, edition: input.edition,
          effectiveFrom: input.effectiveFrom, fileName: input.fileName, extractionMethod: input.extractionMethod, status: 'processing',
          chunkCount: 0, publishedAt: null, updatedAt: now(),
        }
        source.versions.unshift(version)
        // Simulate the ingestion job: pages, then embeddings, then saving, finishing a few seconds later.
        const steps: NonNullable<SourceVersion['progress']>[] = [
          { stage: 'pages', done: 0, total: 40 }, { stage: 'pages', done: 18, total: 40 }, { stage: 'pages', done: 40, total: 40 },
          { stage: 'embedding', done: 64, total: 128 }, { stage: 'saving', done: 0, total: 128 },
        ]
        steps.forEach((step, i) => setTimeout(() => { version.progress = step }, 900 * (i + 1)))
        setTimeout(() => {
          version.status = 'review'
          version.progress = null
          version.chunkCount = 128
          version.updatedAt = now()
        }, 6000)
        return clone(version)
      },
      async publishVersion(versionId) {
        await wait()
        const { source, version } = findVersion(versionId)
        if (version.status !== 'review') throw new ApiError('invalid_state', 'يمكن نشر الإصدارات قيد المراجعة فقط.')
        for (const v of source.versions) if (v.status === 'active') { v.status = 'archived'; v.updatedAt = now() }
        version.status = 'active'
        version.publishedAt = now()
        version.updatedAt = now()
      },
      async archiveVersion(versionId) {
        await wait()
        const { version } = findVersion(versionId)
        version.status = 'archived'
        version.updatedAt = now()
      },
      async deleteVersion(versionId) {
        await wait()
        const { source, version } = findVersion(versionId)
        if (version.publishedAt || version.status === 'active' || version.status === 'processing') throw new ApiError('invalid_state', 'يُحذف الإصدار الذي لم يُنشر فقط.')
        source.versions.splice(source.versions.indexOf(version), 1)
        if (!source.versions.length) sources.splice(sources.indexOf(source), 1)
      },
      async reindexVersion(versionId) {
        await wait()
        const { version } = findVersion(versionId)
        const previous = version.status
        version.status = 'processing'
        setTimeout(() => { version.status = previous; version.updatedAt = now() }, 4000)
      },
      async listRatings() {
        await wait()
        return clone(ratings)
      },
      async listFeedback() {
        await wait()
        return clone(feedback)
      },
      async setFeedbackStatus(id, status) {
        await wait(150)
        const row = feedback.find((f) => f.id === id)
        if (row) row.status = status
      },
      async listAiRuns(f) {
        await wait()
        const problem = (r: AiRunRow) => !!r.errorCode || !!r.refusalCategory || r.fallbackUsed || ['failed', 'refused', 'needs_attention'].includes(r.status)
        const rows = clone(AI_RUNS).filter((r) => (!f.id || r.id === f.id) && (!f.runType || r.runType === f.runType) && (!f.problems || problem(r))
          && (!f.from || r.createdAt >= f.from) && (!f.to || r.createdAt.slice(0, 10) <= f.to))
        const lat = rows.map((r) => r.latencyMs).filter((v): v is number => v !== null).sort((a, b) => a - b)
        const pct = (q: number) => lat.length ? Math.round(lat[Math.min(lat.length - 1, Math.ceil(q * lat.length) - 1)]!) : null
        const cv = rows.map((r) => r.citationValidity).filter((v): v is number => v !== null)
        const sum = (k: 'costUsd' | 'inputTokens' | 'outputTokens' | 'cacheReadTokens') => rows.reduce((t, r) => t + r[k], 0)
        const summary: AiRunSummary = {
          runs: rows.length, shown: rows.length, costUsd: Math.round(sum('costUsd') * 10_000) / 10_000,
          inputTokens: sum('inputTokens'), outputTokens: sum('outputTokens'), cacheReadTokens: sum('cacheReadTokens'),
          latencyP50Ms: pct(0.5), latencyP90Ms: pct(0.9),
          citationValidity: cv.length ? Math.round(cv.reduce((a, b) => a + b, 0) / cv.length * 1000) / 1000 : null,
          fallbacks: rows.filter((r) => r.fallbackUsed).length, errors: rows.filter((r) => r.errorCode).length,
          runTypes: [...new Set(AI_RUNS.map((r) => r.runType))].sort(),
        }
        return { rows, summary }
      },
      async aiCosts(range) {
        await wait()
        const days = range === '7d' ? 7 : range === '90d' ? 90 : 30
        const daily = buildCostDays(90).slice(-days).map((d) => ({ ...d, day: shiftDates(`${d.day}T12:00:00Z`, offset).slice(0, 10) }))
        const total = Math.round(daily.reduce((t, d) => t + d.costUsd, 0) * 100) / 100
        const group = (rows: { key: string; share: number; avg: number; outputPerRun: number }[]) => rows.map((g) => {
          const cost = Math.round(total * g.share * 100) / 100
          const runs = Math.max(1, Math.round(cost / g.avg))
          return { key: g.key, runs, costUsd: cost, avgCostUsd: Math.round((cost / runs) * 1000) / 1000, outputTokens: runs * g.outputPerRun }
        })
        const byUse = group(COST_SHARES.byUse)
        const runs = byUse.reduce((t, g) => t + g.runs, 0)
        const output = byUse.reduce((t, g) => t + g.outputTokens, 0)
        return {
          range, totalUsd: total, runs, avgPerDayUsd: Math.round((total / days) * 100) / 100,
          tokens: { input: Math.round(output * 0.9), output, cacheRead: Math.round(output * 1.6), cacheWrite: Math.round(output * 0.12) },
          cacheHitRate: 0.61, daily, byUse, byModel: group(COST_SHARES.byModel),
          topDentists: COST_SHARES.topDentists.map((d) => ({ id: d.id, name: d.name, runs: Math.round(runs * d.share), costUsd: Math.round(total * d.share * 100) / 100 })),
          spendLimit: clone(spend),
        }
      },
      async spendLimit() {
        await wait()
        return clone(spend)
      },
      async setSpendLimit(usd) {
        await wait()
        if (!(usd >= 1 && usd <= 10000)) throw new ApiError('validation_failed', 'الحد بين 1 و10000 دولار.')
        Object.assign(spend, { dailyLimitUsd: usd, usedShare: Math.round((spend.todayUsd / usd) * 1000) / 1000, updatedAt: new Date().toISOString(), updatedBy: 'admin' })
        return clone(spend)
      },
      async reviewTimes(range) {
        await wait()
        return { range, ...clone(REVIEW_TIMES) }
      },
      async listEvalCandidates() {
        await wait()
        return clone(evalCandidates)
      },
      async createEvalCandidate(input) {
        await wait()
        if (input.question.trim().length < 10) throw new ApiError('validation_failed', 'اكتب سؤالًا كاملًا (10 أحرف على الأقل).')
        const row = { ...clone(input), id: `e${Date.now()}`, createdAt: new Date().toISOString() }
        evalCandidates.unshift(row)
        return clone(row)
      },
      async deleteEvalCandidate(id) {
        await wait()
        const i = evalCandidates.findIndex((c) => c.id === id)
        if (i >= 0) evalCandidates.splice(i, 1)
      },
      async exportEvalCandidates() {
        await wait()
        const q = (v: string) => JSON.stringify(v)
        const items = [...evalCandidates].reverse().flatMap((c, i) => [
          `  - id: f${String(i + 1).padStart(2, '0')}`, `    topic: ${q(c.topic || 'feedback')}`, `    question: ${q(c.question)}`, `    answerable: ${c.answerable}`,
          `    gold: [${c.gold.map((g) => `{${Object.entries(g).map(([k, v]) => `${k}: ${typeof v === 'number' ? v : q(String(v))}`).join(', ')}}`).join(', ')}]`,
        ])
        return ['# Consultant eval items written by admins from poorly rated answers. Synthetic questions only.', 'kind: consult', 'verified: false', 'items:', ...items].join('\n') + '\n'
      },
      ...evals,
    },
    dc: createDcMocks(wait),
    dcOversight: createDcOversightMocks(wait),
    nda: createNdaMocks(wait),
    team: createTeamMocks(users, me, wait),
    security: createSecurityMocks(wait),
  }
}

export { DEMO_NOW }
