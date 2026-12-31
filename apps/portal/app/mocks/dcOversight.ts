// Fake /api/v1/admin/dc oversight routes for the dashboard's mock mode, shaped like AdminOversightController
// (docs/dental-consent-api.md §12.5). Synthetic clinics, people and consent trails only; no patient appears anywhere,
// as on the server. One consent's chain is broken on purpose so the chain check can show both states.
import { ApiError } from '~/types/client'
import type { DcAuditFilters, DcAuditRow, DcChainResult, DcClinicRow, DcOversightApi, DcOversightSettings, DcOverview, DcPage } from '~/types/dcOversight'
import { DC_PROPOSAL_SEEDS } from './dcData'
import { AUDIT_PER_PAGE, CLINICS_PER_PAGE } from '~/services/dcOversight'

const clone = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T
const DAY = 86_400_000
const KB = 1024
const MB = 1024 * KB

interface ClinicSeed { nameAr: string; nameEn: string; city: string; members: number; doctors: number; consents: number; storage: number; daysAgo: number; demo?: boolean; status?: string }

// Clinic names are invented; «(تجريبية)» marks every one as synthetic.
const CLINIC_SEEDS: ClinicSeed[] = [
  { nameAr: 'عيادة الندى لطب الأسنان (تجريبية)', nameEn: 'Alnada Dental Clinic (demo)', city: 'الرياض', members: 9, doctors: 4, consents: 412, storage: 486 * MB, daysAgo: 64 },
  { nameAr: 'مجمع الواحة لطب الأسنان (تجريبي)', nameEn: 'Alwaha Dental Complex (demo)', city: 'جدة', members: 14, doctors: 7, consents: 655, storage: 812 * MB, daysAgo: 58 },
  { nameAr: 'عيادة اللؤلؤة للتقويم (تجريبية)', nameEn: 'Pearl Orthodontics (demo)', city: 'الدمام', members: 5, doctors: 2, consents: 138, storage: 171 * MB, daysAgo: 51 },
  { nameAr: 'مركز الابتسامة الطبي (تجريبي)', nameEn: 'Smile Medical Centre (demo)', city: 'الخبر', members: 7, doctors: 3, consents: 264, storage: 318 * MB, daysAgo: 47 },
  { nameAr: 'عيادة الشفاء لجراحة الفم (تجريبية)', nameEn: 'Shifa Oral Surgery (demo)', city: 'المدينة المنورة', members: 4, doctors: 2, consents: 97, storage: 129 * MB, daysAgo: 40 },
  { nameAr: 'عيادة الريحان لأسنان الأطفال (تجريبية)', nameEn: 'Rayhan Paediatric Dentistry (demo)', city: 'مكة المكرمة', members: 6, doctors: 3, consents: 183, storage: 204 * MB, daysAgo: 33 },
  { nameAr: 'عيادة النخبة لطب الأسنان (تجريبية)', nameEn: 'Elite Dental (demo)', city: 'أبها', members: 3, doctors: 1, consents: 41, storage: 52 * MB, daysAgo: 26, status: 'suspended' },
  { nameAr: 'مجمع الفيصلية لطب الأسنان (تجريبي)', nameEn: 'Faisaliah Dental (demo)', city: 'الرياض', members: 11, doctors: 5, consents: 377, storage: 441 * MB, daysAgo: 21 },
  { nameAr: 'عيادة السواحل لطب الأسنان (تجريبية)', nameEn: 'Sawahil Dental (demo)', city: 'ينبع', members: 2, doctors: 1, consents: 12, storage: 14 * MB, daysAgo: 12 },
  { nameAr: 'عيادة العرض التوضيحي', nameEn: 'Demo clinic', city: 'الرياض', members: 3, doctors: 1, consents: 26, storage: 9 * MB, daysAgo: 70, demo: true },
  { nameAr: 'عيادة الحكمة لطب الأسنان (تجريبية)', nameEn: 'Hikma Dental (demo)', city: 'تبوك', members: 5, doctors: 2, consents: 74, storage: 88 * MB, daysAgo: 9 },
  { nameAr: 'عيادة الأفق لزراعة الأسنان (تجريبية)', nameEn: 'Ofoq Implant Clinic (demo)', city: 'الطائف', members: 4, doctors: 2, consents: 59, storage: 77 * MB, daysAgo: 6 },
  { nameAr: 'عيادة المرجان لطب الأسنان (تجريبية)', nameEn: 'Marjan Dental (demo)', city: 'حائل', members: 3, doctors: 1, consents: 18, storage: 23 * MB, daysAgo: 4 },
  { nameAr: 'عيادة البيان لعلاج العصب (تجريبية)', nameEn: 'Bayan Endodontics (demo)', city: 'بريدة', members: 2, doctors: 1, consents: 7, storage: 8 * MB, daysAgo: 2 },
  { nameAr: 'مجمع الرواد لطب الأسنان (تجريبي)', nameEn: 'Ruwad Dental Complex (demo)', city: 'جازان', members: 8, doctors: 4, consents: 0, storage: 0, daysAgo: 1 },
  { nameAr: 'عيادة الزهراء لطب الأسنان (تجريبية)', nameEn: 'Zahra Dental (demo)', city: 'نجران', members: 2, doctors: 1, consents: 33, storage: 37 * MB, daysAgo: 15 },
  { nameAr: 'عيادة الأمل لطب الأسنان (تجريبية)', nameEn: 'Amal Dental (demo)', city: 'القصيم', members: 4, doctors: 2, consents: 66, storage: 71 * MB, daysAgo: 18 },
  { nameAr: 'عيادة الجود لطب الأسنان (تجريبية)', nameEn: 'Joud Dental (demo)', city: 'الجبيل', members: 3, doctors: 2, consents: 48, storage: 60 * MB, daysAgo: 29 },
  { nameAr: 'عيادة النور لطب الأسنان (تجريبية)', nameEn: 'Noor Dental (demo)', city: 'الأحساء', members: 6, doctors: 3, consents: 121, storage: 133 * MB, daysAgo: 36 },
  { nameAr: 'عيادة البدر لطب الأسنان (تجريبية)', nameEn: 'Badr Dental (demo)', city: 'الباحة', members: 2, doctors: 1, consents: 15, storage: 19 * MB, daysAgo: 43 },
  { nameAr: 'عيادة الصفوة لتجميل الأسنان (تجريبية)', nameEn: 'Safwa Cosmetic Dentistry (demo)', city: 'الرياض', members: 7, doctors: 3, consents: 202, storage: 236 * MB, daysAgo: 49 },
  { nameAr: 'عيادة الرحمة لطب الأسنان (تجريبية)', nameEn: 'Rahma Dental (demo)', city: 'عرعر', members: 3, doctors: 1, consents: 22, storage: 26 * MB, daysAgo: 55 },
  { nameAr: 'عيادة الضياء لطب الأسنان (تجريبية)', nameEn: 'Diyaa Dental (demo)', city: 'سكاكا', members: 2, doctors: 1, consents: 9, storage: 11 * MB, daysAgo: 60 },
  { nameAr: 'عيادة السلام لطب الأسنان (تجريبية)', nameEn: 'Salam Dental (demo)', city: 'الخرج', members: 4, doctors: 2, consents: 57, storage: 63 * MB, daysAgo: 62 },
  { nameAr: 'عيادة الوفاء لطب الأسنان (تجريبية)', nameEn: 'Wafa Dental (demo)', city: 'القنفذة', members: 3, doctors: 1, consents: 28, storage: 31 * MB, daysAgo: 66 },
  { nameAr: 'عيادة الينبوع لطب الأسنان (تجريبية)', nameEn: 'Yanbou Dental (demo)', city: 'المجمعة', members: 2, doctors: 1, consents: 11, storage: 13 * MB, daysAgo: 68 },
  { nameAr: 'عيادة الهدى لطب الأسنان (تجريبية)', nameEn: 'Huda Dental (demo)', city: 'رابغ', members: 3, doctors: 2, consents: 35, storage: 40 * MB, daysAgo: 69 },
]

// Staff and doctors of the trail; names are synthetic.
const ACTORS = [
  { id: 'a1f0c2d4-0000-4000-8000-000000000001', name: 'د. ريم العتيبي (تجريبي)', role: 'owner' },
  { id: 'a1f0c2d4-0000-4000-8000-000000000002', name: 'د. خالد الحربي (تجريبي)', role: 'doctor' },
  { id: 'a1f0c2d4-0000-4000-8000-000000000003', name: 'هند القحطاني (موظفة تجريبية)', role: 'staff' },
  { id: 'a1f0c2d4-0000-4000-8000-000000000004', name: 'د. سامي الزهراني (تجريبي)', role: 'admin' },
]

// A consent's life as its events (the happy path of §9.1 and §12.1); `revision_no` as the server records it.
const SIGNED_TRAIL: [string, number, Record<string, unknown>][] = [
  ['created', 0, { kind: 'treatment', revision_no: 1, procedures_count: 2 }],
  ['identity_document_checked', 2, {}],
  ['preview_opened', 0, { revision_no: 1 }],
  ['customised', 1, { revision_no: 2, base_revision_no: 1, mode: 'additional_text', changes_count: 1 }],
  ['preview_opened', 1, { revision_no: 2 }],
  ['presented', 2, { revision_no: 2, signatory_role: 'patient' }],
  ['review_completed', 2, { revision_no: 2 }],
  ['signature_captured', 2, { revision_no: 2, replaced: false }],
  ['consent_confirmed', 2, { revision_no: 2 }],
  ['finalized', 1, { revision_no: 2 }],
  ['pdf_generated', 1, { sha256: '9f2c41d0a7be5e13c08d6f4a2b19e7c35d0a8f61b2c4e7d9a1f3b5c7d9e0f2a4' }],
  ['signature_image_deleted', 1, {}],
  ['pdf_downloaded', 1, {}],
]

interface Trail { number: string; clinic: number; steps: number; startDaysAgo: number }

const TRAILS: Trail[] = [
  { number: 'DC-2026-000231', clinic: 0, steps: 13, startDaysAgo: 0.2 },
  { number: 'DC-2026-000229', clinic: 1, steps: 9, startDaysAgo: 0.6 },
  { number: 'DC-2026-000226', clinic: 3, steps: 6, startDaysAgo: 1.4 },
  { number: 'DC-2026-000218', clinic: 1, steps: 13, startDaysAgo: 2.5 },
  { number: 'DC-2026-000214', clinic: 7, steps: 12, startDaysAgo: 3.2 },
  { number: 'DC-2026-000207', clinic: 5, steps: 3, startDaysAgo: 5.1 },
  { number: 'DC-2026-000198', clinic: 2, steps: 13, startDaysAgo: 8.7 },
]

/** The consent whose stored trail no longer matches its hashes (an edited event), for the chain check. */
export const DC_BROKEN_CHAIN = 'DC-2026-000214'

function buildAudit(now: number): DcAuditRow[] {
  const rows: Omit<DcAuditRow, 'id'>[] = []
  for (const t of TRAILS) {
    const clinic = CLINIC_SEEDS[t.clinic]!
    SIGNED_TRAIL.slice(0, t.steps).forEach(([event, actor, metadata], i) => {
      const a = ACTORS[actor]!
      rows.push({
        consentNumber: t.number, clinicName: clinic.nameAr, clinicNameEn: clinic.nameEn, event,
        actor: { id: a.id, name: a.name, role: a.role },
        occurredAt: new Date(now - t.startDaysAgo * DAY + i * 7 * 60_000).toISOString().replace(/\.\d{3}Z$/, 'Z'),
        metadata: clone(metadata),
      })
    })
  }
  // Ids follow time, as the bigserial does; newest first.
  return rows.sort((a, b) => a.occurredAt.localeCompare(b.occurredAt)).map((r, i) => ({ id: 4100 + i, ...r })).reverse()
}

function pageOf<T>(all: T[], cursor: string | null | undefined, perPage: number): DcPage<T> {
  const start = cursor ? Number(atob(cursor)) || 0 : 0
  const rows = all.slice(start, start + perPage)
  return { rows: clone(rows), nextCursor: start + perPage < all.length ? btoa(String(start + perPage)) : null }
}

export function createDcOversightMocks(wait: () => Promise<void>): DcOversightApi {
  const now = Date.now()
  const clinics: DcClinicRow[] = CLINIC_SEEDS.map((c, i) => ({
    id: `dc-clinic-${String(i + 1).padStart(2, '0')}`, nameAr: c.nameAr, nameEn: c.nameEn, city: c.city, status: c.status ?? 'active', isDemo: !!c.demo,
    membersCount: c.members, doctorsCount: c.doctors, consentsCount: c.consents, storageBytes: c.storage,
    createdAt: new Date(now - c.daysAgo * DAY).toISOString().replace(/\.\d{3}Z$/, 'Z'),
  })).sort((a, b) => (b.createdAt ?? '').localeCompare(a.createdAt ?? ''))
  const audit = buildAudit(now)
  const totalConsents = clinics.reduce((n, c) => n + c.consentsCount, 0)
  const totalBytes = clinics.reduce((n, c) => n + c.storageBytes, 0)

  return {
    async overview(): Promise<DcOverview> {
      await wait()
      const signed = Math.round(totalConsents * 0.78)
      const byStatus: Record<string, number> = {
        draft: 61, awaiting_patient_review: 9, awaiting_signature: 4, awaiting_doctor_finalization: 12,
        signed, declined: 23, withdrawn: 14, superseded: 7,
      }
      byStatus.draft = totalConsents - Object.entries(byStatus).filter(([k]) => k !== 'draft').reduce((n, [, v]) => n + v, 0)
      const pdfBytes = Math.round(totalBytes * 0.71)
      const sheetBytes = Math.round(totalBytes * 0.22)
      const jsonBytes = Math.round(totalBytes * 0.012)
      const logoBytes = 41 * MB
      const snapshotBytes = totalBytes - pdfBytes - sheetBytes - jsonBytes - logoBytes - 2 * MB
      const byKind = {
        final_pdf: { files: signed, bytes: pdfBytes },
        json_export: { files: signed, bytes: jsonBytes },
        exam_sheet: { files: totalConsents - 140, bytes: sheetBytes },
        signature: { files: 12, bytes: 2 * MB },
        logo: { files: clinics.length + 9, bytes: logoBytes },
        logo_snapshot: { files: signed, bytes: snapshotBytes },
      }
      return {
        clinics: clinics.length,
        doctors: clinics.reduce((n, c) => n + c.doctorsCount, 0),
        staff: clinics.reduce((n, c) => n + c.membersCount - c.doctorsCount, 0),
        consentsByStatus: byStatus,
        signedLast30Days: 486,
        pendingProposals: DC_PROPOSAL_SEEDS.filter((p) => p.status === 'pending').length,
        storage: { files: Object.values(byKind).reduce((n, k) => n + k.files, 0), bytes: Object.values(byKind).reduce((n, k) => n + k.bytes, 0), byKind },
      }
    },

    async listClinics(q, cursor) {
      await wait()
      const needle = q.trim().toLowerCase()
      const found = needle ? clinics.filter((c) => c.nameAr.toLowerCase().includes(needle) || (c.nameEn ?? '').toLowerCase().includes(needle)) : clinics
      return pageOf(found, cursor, CLINICS_PER_PAGE)
    },

    async setClinicDemo(id, isDemo) {
      await wait()
      const clinic = clinics.find((c) => c.id === id)
      if (!clinic) throw new ApiError('not_found', 'العيادة غير موجودة.')
      clinic.isDemo = isDemo
      return isDemo
    },

    async listAudit(f: DcAuditFilters, cursor) {
      await wait()
      if (f.from && f.to && f.to < f.from) {
        throw new ApiError('validation_failed', 'تحقق من البيانات المدخلة.', { fields: { to: ['يجب أن يكون تاريخ النهاية بعد البداية أو مساويًا لها.'] }, codes: { to: ['after_or_equal'] } })
      }
      const number = f.consentNumber?.trim().toUpperCase()
      const day = (iso: string) => new Date(new Date(iso).getTime() + 3 * 3_600_000).toISOString().slice(0, 10) // Riyadh, UTC+3
      const found = audit.filter((r) => (!number || r.consentNumber.startsWith(number))
        && (!f.events?.length || f.events.includes(r.event))
        && (!f.from || day(r.occurredAt) >= f.from) && (!f.to || day(r.occurredAt) <= f.to))
      return pageOf(found, cursor, AUDIT_PER_PAGE)
    },

    async checkChain(consentNumber): Promise<DcChainResult> {
      await wait()
      const number = consentNumber.trim().toUpperCase()
      const trail = TRAILS.find((t) => t.number === number)
      if (!trail) throw new ApiError('not_found', 'العنصر المطلوب غير موجود.')
      const rows = audit.filter((r) => r.consentNumber === number).sort((a, b) => a.id - b.id)
      const broken = number === DC_BROKEN_CHAIN
      return {
        consentNumber: number, clinicName: CLINIC_SEEDS[trail.clinic]!.nameAr, ok: !broken, events: rows.length,
        checked: broken ? 3 : rows.length, firstBreakId: broken ? rows[3]!.id : null, reason: broken ? 'hash_mismatch' : null,
      }
    },

    async settings(): Promise<DcOversightSettings> {
      await wait()
      return {
        signatureProvider: { id: 'none', configured: false },
        docgen: { reachable: true, status: 'ok', version: null, components: { tesseract: '5.3.4', weasyprint: '63.1' } },
        retention: { examSheet: 'indefinite' },
      }
    },
  }
}
