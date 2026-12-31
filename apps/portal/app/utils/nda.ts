// Pure helpers for «اتفاقية عدم الإفصاح» (pages/admin/nda.vue), unit-tested in tests/nda.test.ts.
import type { NdaAcceptanceRow, NdaDraftInput, NdaStatus } from '~/types/nda'

export const NDA_STATUS: Record<NdaStatus, { label: string; badge: string }> = {
  draft: { label: 'مسودة', badge: 'b-amber' },
  current: { label: 'الحالية', badge: 'b-green' },
  superseded: { label: 'سابقة', badge: 'b-gray' },
}

// The same limits as AdminNdaController.
export const NDA_LIMITS = { titleMin: 3, titleMax: 200, bodyMin: 20, bodyMax: 60000 }

/** Arabic error for the draft form, or null when it can be saved. */
export function draftProblem(input: NdaDraftInput): string | null {
  const title = input.title.trim()
  const body = input.bodyAr.trim()
  if (title.length < NDA_LIMITS.titleMin) return 'اكتب عنوانًا من 3 أحرف على الأقل.'
  if (title.length > NDA_LIMITS.titleMax) return 'العنوان أطول من 200 حرف.'
  if (body.length < NDA_LIMITS.bodyMin) return 'النص العربي قصير جدًا (20 حرفًا على الأقل).'
  if (input.bodyAr.length > NDA_LIMITS.bodyMax || (input.bodyEn ?? '').length > NDA_LIMITS.bodyMax) return 'النص أطول من الحد المسموح.'
  return null
}

/** The form's values as sent: trimmed title, an empty English text as null. */
export function cleanDraft(input: NdaDraftInput): NdaDraftInput {
  const en = input.bodyEn?.trim() ?? ''
  return { title: input.title.trim(), bodyAr: input.bodyAr, bodyEn: en === '' ? null : input.bodyEn }
}

const riyadhDate = new Intl.DateTimeFormat('ar-SA-u-ca-gregory-nu-latn', { timeZone: 'Asia/Riyadh', day: 'numeric', month: 'short', year: 'numeric' })
const riyadhTime = new Intl.DateTimeFormat('ar-SA-u-nu-latn', { timeZone: 'Asia/Riyadh', hour: 'numeric', minute: '2-digit', second: '2-digit' })

/** «26 ديس 2026 · 5:42:10 م» in Asia/Riyadh, whatever the browser's zone. */
export function formatRiyadh(iso: string): string {
  const date = new Date(iso)
  return Number.isNaN(date.getTime()) ? '—' : `${riyadhDate.format(date)} · ${riyadhTime.format(date)}`
}

/** «12 من 40 (30%)»; no dentists: just the count. */
export function acceptanceRate(accepted: number, dentists: number): string {
  if (dentists <= 0) return String(accepted)
  return `${accepted} من ${dentists} (${Math.round((Math.min(accepted, dentists) / dentists) * 100)}%)`
}

const PLATFORM: Record<string, string> = { ios: 'iOS', android: 'Android', web: 'الويب' }
export const platformLabel = (p: string | null) => (p ? PLATFORM[p] ?? p : '—')

export const NDA_CSV_HEADER = ['وقت الموافقة (الرياض)', 'وقت الموافقة (UTC)', 'الطبيب', 'الاسم عند الموافقة', 'الإصدار', 'IP', 'إصدار التطبيق', 'المنصة', 'المتصفح/الجهاز', 'بصمة النص (SHA-256)']

export function acceptanceCsvRows(rows: NdaAcceptanceRow[]): (string | number | null)[][] {
  return rows.map((r) => [formatRiyadh(r.acceptedAt), r.acceptedAt, r.dentistName, r.signerName, r.version, r.ip, r.appVersion, platformLabel(r.platform), r.userAgent, r.contentSha256])
}
