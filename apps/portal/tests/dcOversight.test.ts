import { beforeEach, describe, expect, it, vi } from 'vitest'
import { createDcOversightMocks, DC_BROKEN_CHAIN } from '~/mocks/dcOversight'
import type { DcRequest } from '~/services/dc'
import { auditQuery, createDcOversightHttpApi } from '~/services/dcOversight'
import type { DcOversightApi } from '~/types/dcOversight'
import { DC_CONSENT_STATUS, DC_EVENT_LABELS, DC_FILE_KIND, dcLabel, formatBytes, metadataPairs } from '~/utils/dcOversight'

describe('oversight formatting', () => {
  it('formats sizes in base 1024 with Arabic units', () => {
    expect(formatBytes(0)).toBe('0 بايت')
    expect(formatBytes(-5)).toBe('0 بايت')
    expect(formatBytes(512)).toBe('512 بايت')
    expect(formatBytes(1536)).toBe('1.5 ك.بايت')
    expect(formatBytes(10 * 1024 * 1024)).toBe('10 م.بايت')
    expect(formatBytes(3.25 * 1024 ** 3)).toBe('3.3 ج.بايت')
    expect(formatBytes(2048 * 1024 ** 4)).toBe('2,048 ت.بايت')
  })

  it('shortens ids in event metadata and keeps the keys as stored', () => {
    expect(metadataPairs({ revision_no: 2, file_id: '0193f1a2-7c4b-7d10-9a2e-5b6c7d8e9f00', replaced: false, codes: ['a', 'b'], none: null }))
      .toEqual([{ key: 'revision_no', value: '2' }, { key: 'file_id', value: '0193f1a2…' }, { key: 'replaced', value: 'false' }, { key: 'codes', value: 'a، b' }, { key: 'none', value: '—' }])
    expect(metadataPairs({ sha256: 'a'.repeat(64) })).toEqual([{ key: 'sha256', value: `${'a'.repeat(12)}…` }])
  })

  it('labels every status, file kind and event, and shows an unknown value as it is', () => {
    expect(Object.keys(DC_CONSENT_STATUS)).toEqual(['draft', 'awaiting_patient_review', 'awaiting_signature', 'awaiting_doctor_finalization', 'signed', 'declined', 'withdrawn', 'superseded'])
    expect(Object.keys(DC_FILE_KIND).sort()).toEqual(['exam_sheet', 'final_pdf', 'json_export', 'logo', 'logo_snapshot', 'signature'])
    for (const e of ['finalized', 'pdf_generated', 'signature_image_deleted', 'pdf_downloaded', 'document_retrieved', 'session_cancelled', 'withdrawal_created', 'addendum_created', 'correction_created', 'withdrawn', 'superseded']) {
      expect(DC_EVENT_LABELS[e], e).toBeTruthy()
    }
    expect(dcLabel(DC_EVENT_LABELS, 'something_new')).toBe('something_new')
    expect(dcLabel(DC_CONSENT_STATUS, 'signed')).toBe('موقَّع')
  })
})

describe('oversight HTTP client', () => {
  let request: ReturnType<typeof vi.fn>
  let api: DcOversightApi
  beforeEach(() => {
    request = vi.fn()
    api = createDcOversightHttpApi(request as unknown as DcRequest)
  })

  it('reads the overview and keeps status and kind keys as the API sends them', async () => {
    request.mockResolvedValue({ data: {
      clinics: 3, doctors: 5, staff: 2, consents_by_status: { draft: 1, awaiting_patient_review: 2, signed: 7 }, signed_last_30_days: 4, pending_proposals: 1,
      storage: { files: 9, bytes: 4096, by_kind: { final_pdf: { files: 7, bytes: 3000 }, exam_sheet: { files: 2, bytes: 1096 } } },
    } })
    const o = await api.overview()
    expect(request).toHaveBeenCalledWith('/api/v1/admin/dc/overview', undefined)
    expect(o).toEqual({
      clinics: 3, doctors: 5, staff: 2, consentsByStatus: { draft: 1, awaiting_patient_review: 2, signed: 7 }, signedLast30Days: 4, pendingProposals: 1,
      storage: { files: 9, bytes: 4096, byKind: { final_pdf: { files: 7, bytes: 3000 }, exam_sheet: { files: 2, bytes: 1096 } } },
    })
  })

  it('pages clinics with the cursor and the search', async () => {
    request.mockResolvedValue({ data: [{ id: 'c1', name_ar: 'عيادة', name_en: null, city: 'جدة', status: 'active', is_demo: true, members_count: 3, doctors_count: 1, consents_count: 9, storage_bytes: 2048, created_at: '2026-12-01T09:00:00Z' }], meta: { next_cursor: 'abc' } })
    const page = await api.listClinics('  ندى ', null)
    expect(request).toHaveBeenLastCalledWith('/api/v1/admin/dc/clinics', { query: { q: 'ندى', per_page: '25' } })
    expect(page).toEqual({ nextCursor: 'abc', rows: [{ id: 'c1', nameAr: 'عيادة', nameEn: null, city: 'جدة', status: 'active', isDemo: true, membersCount: 3, doctorsCount: 1, consentsCount: 9, storageBytes: 2048, createdAt: '2026-12-01T09:00:00Z' }] })
    request.mockResolvedValue({ data: [], meta: { next_cursor: null } })
    expect(await api.listClinics('', 'abc')).toEqual({ rows: [], nextCursor: null })
    expect(request).toHaveBeenLastCalledWith('/api/v1/admin/dc/clinics', { query: { per_page: '25', cursor: 'abc' } })
  })

  it('marks a clinic as demo and returns the saved value', async () => {
    request.mockResolvedValue({ data: { id: 'c 1', is_demo: true } })
    expect(await api.setClinicDemo('c 1', true)).toBe(true)
    expect(request).toHaveBeenLastCalledWith('/api/v1/admin/dc/clinics/c%201', { method: 'PATCH', body: { is_demo: true } })
    request.mockResolvedValue({ data: { id: 'c 1', is_demo: false } })
    expect(await api.setClinicDemo('c 1', false)).toBe(false)
  })

  it('sends the audit filters, asks for both spellings of finalised, and keeps metadata keys', async () => {
    expect(auditQuery({ consentNumber: ' dc-2026-0001 ', events: ['finalized', 'created'], from: '2026-12-01', to: null }))
      .toEqual({ consent_number: 'DC-2026-0001', event: 'finalized,finalised,created', from: '2026-12-01' })
    expect(auditQuery({ consentNumber: '', events: [] })).toEqual({})

    request.mockResolvedValue({ data: [{ id: 12, consent_number: 'DC-2026-000001', clinic_name: 'عيادة', clinic_name_en: 'Clinic', event: 'preview_opened', actor: { id: 'u1', name: 'د. تجريبي', role: 'owner' }, occurred_at: '2026-12-18T10:00:00Z', metadata: { revision_no: 2 } }, { id: 11, consent_number: 'DC-2026-000001', clinic_name: 'عيادة', event: 'created', actor: null, occurred_at: '2026-12-18T09:00:00Z', metadata: {} }], meta: { next_cursor: null } })
    const page = await api.listAudit({ events: ['preview_opened'] }, 'cur')
    expect(request).toHaveBeenLastCalledWith('/api/v1/admin/dc/audit', { query: { event: 'preview_opened', per_page: '50', cursor: 'cur' } })
    expect(page.rows[0]).toMatchObject({ id: 12, consentNumber: 'DC-2026-000001', actor: { id: 'u1', name: 'د. تجريبي', role: 'owner' }, metadata: { revision_no: 2 } })
    expect(page.rows[1]!.actor).toBeNull()
  })

  it('checks a chain by its upper-cased number and reads settings', async () => {
    request.mockResolvedValue({ data: { consent_id: 'x', consent_number: 'DC-2026-000002', clinic_name: 'عيادة', ok: false, events: 6, checked: 3, first_break_id: 41, reason: 'hash_mismatch' } })
    expect(await api.checkChain(' dc-2026-000002 ')).toEqual({ consentNumber: 'DC-2026-000002', clinicName: 'عيادة', ok: false, events: 6, checked: 3, firstBreakId: 41, reason: 'hash_mismatch' })
    expect(request).toHaveBeenLastCalledWith('/api/v1/admin/dc/audit/chain/DC-2026-000002', undefined)

    request.mockResolvedValue({ data: { digital_signature_provider: { id: 'none', configured: false }, docgen: { reachable: false, status: null, version: null, components: { tesseract: null, weasyprint: null } }, retention: { exam_sheet: 'indefinite' } } })
    expect(await api.settings()).toEqual({
      signatureProvider: { id: 'none', configured: false },
      docgen: { reachable: false, status: null, version: null, components: { tesseract: null, weasyprint: null } },
      retention: { examSheet: 'indefinite' },
    })
  })
})

describe('oversight fake API', () => {
  let api: DcOversightApi
  beforeEach(() => { api = createDcOversightMocks(() => Promise.resolve()) })

  it('gives consistent overview counts', async () => {
    const o = await api.overview()
    expect(Object.keys(o.consentsByStatus).sort()).toEqual(Object.keys(DC_CONSENT_STATUS).sort())
    expect(Object.values(o.consentsByStatus).every((n) => n >= 0)).toBe(true)
    expect(o.storage.bytes).toBe(Object.values(o.storage.byKind).reduce((n, k) => n + k.bytes, 0))
    expect(o.storage.files).toBe(Object.values(o.storage.byKind).reduce((n, k) => n + k.files, 0))
    expect(o.pendingProposals).toBe(3)
    expect(o.clinics).toBeGreaterThan(25)
  })

  it('pages clinics newest first and searches both names', async () => {
    const first = await api.listClinics('')
    expect(first.rows).toHaveLength(25)
    expect(first.nextCursor).not.toBeNull()
    const dates = first.rows.map((c) => c.createdAt!)
    expect(dates).toEqual([...dates].sort().reverse())
    const second = await api.listClinics('', first.nextCursor)
    expect(second.nextCursor).toBeNull()
    expect(new Set([...first.rows, ...second.rows].map((c) => c.id)).size).toBe(first.rows.length + second.rows.length)
    expect((await api.listClinics('pearl')).rows.map((c) => c.nameEn)).toEqual(['Pearl Orthodontics (demo)'])
    expect((await api.listClinics('اللؤلؤة')).rows).toHaveLength(1)
  })

  it('toggles a clinic in and out of demo mode', async () => {
    const [clinic] = (await api.listClinics('')).rows
    const before = clinic!.isDemo
    expect(await api.setClinicDemo(clinic!.id, !before)).toBe(!before)
    expect((await api.listClinics('')).rows.find((c) => c.id === clinic!.id)!.isDemo).toBe(!before)
    await expect(api.setClinicDemo('missing', true)).rejects.toMatchObject({ code: 'not_found' })
  })

  it('filters the trail and never carries patient data', async () => {
    const all = (await api.listAudit({})).rows
    expect(all.map((r) => r.id)).toEqual([...all.map((r) => r.id)].sort((a, b) => b - a))
    expect(JSON.stringify(all)).not.toMatch(/patient_id|national_id|full_name|mobile/)
    const one = await api.listAudit({ consentNumber: 'dc-2026-000231', events: ['pdf_generated'] })
    expect(one.rows).toHaveLength(1)
    expect(one.rows[0]).toMatchObject({ consentNumber: 'DC-2026-000231', event: 'pdf_generated' })
    await expect(api.listAudit({ from: '2026-12-10', to: '2026-12-01' })).rejects.toMatchObject({ code: 'validation_failed' })
  })

  it('reports an intact chain, the broken one, and an unknown number', async () => {
    await expect(api.checkChain('DC-2026-000231')).resolves.toMatchObject({ ok: true, firstBreakId: null, reason: null, events: 13, checked: 13 })
    const broken = await api.checkChain(DC_BROKEN_CHAIN.toLowerCase())
    expect(broken).toMatchObject({ ok: false, reason: 'hash_mismatch', checked: 3 })
    expect(broken.firstBreakId).toEqual(expect.any(Number))
    await expect(api.checkChain('DC-0000-000000')).rejects.toMatchObject({ code: 'not_found' })
  })

  it('reports no signature provider and indefinite exam-sheet retention', async () => {
    expect(await api.settings()).toMatchObject({ signatureProvider: { id: 'none', configured: false }, retention: { examSheet: 'indefinite' }, docgen: { reachable: true } })
  })
})
