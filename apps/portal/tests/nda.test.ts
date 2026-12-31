import { describe, expect, it, vi } from 'vitest'
import { createNdaMocks } from '~/mocks/nda'
import type { DcRequest } from '~/services/dc'
import { acceptanceQuery, createNdaHttpApi, toAcceptance, toVersion } from '~/services/nda'
import { acceptanceCsvRows, acceptanceRate, cleanDraft, draftProblem, formatRiyadh, NDA_STATUS, platformLabel } from '~/utils/nda'

const noWait = () => Promise.resolve()

describe('nda helpers', () => {
  it('checks the draft like the server', () => {
    expect(draftProblem({ title: 'ا', bodyAr: 'x'.repeat(30), bodyEn: null })).toContain('عنوان')
    expect(draftProblem({ title: 'اتفاقية', bodyAr: 'قصير', bodyEn: null })).toContain('قصير')
    expect(draftProblem({ title: 'اتفاقية', bodyAr: 'ن'.repeat(60001), bodyEn: null })).toContain('أطول')
    expect(draftProblem({ title: 'اتفاقية', bodyAr: 'نص تجريبي طويل بما يكفي للحفظ', bodyEn: null })).toBeNull()
    expect(cleanDraft({ title: '  اتفاقية  ', bodyAr: 'نص', bodyEn: '   ' })).toEqual({ title: 'اتفاقية', bodyAr: 'نص', bodyEn: null })
  })

  it('shows times in Riyadh whatever the browser zone', () => {
    // 22:30 UTC is 01:30 the next day in Riyadh (UTC+3).
    const text = formatRiyadh('2026-12-26T22:30:00Z')
    expect(text).toContain('27')
    expect(text).toContain('1:30')
    expect(formatRiyadh('not a date')).toBe('—')
  })

  it('labels rates, platforms and statuses', () => {
    expect(acceptanceRate(3, 12)).toBe('3 من 12 (25%)')
    expect(acceptanceRate(4, 0)).toBe('4')
    expect(platformLabel('ios')).toBe('iOS')
    expect(platformLabel(null)).toBe('—')
    expect(Object.keys(NDA_STATUS)).toEqual(['draft', 'current', 'superseded'])
  })
})

describe('nda http client', () => {
  it('maps versions and acceptances and sends the API names', async () => {
    const request = vi.fn(async (path: string) => {
      if (path.endsWith('/versions')) {
        return { data: [{ id: 'v2', version: 2, title: 'اتفاقية', body_ar: 'نص', body_en: null, content_sha256: 'b'.repeat(64), published_at: '2026-12-15T08:00:00Z', status: 'current', acceptances_count: 3 }], meta: { dentists_count: 12 } }
      }
      if (path.endsWith('/acceptances')) {
        return { data: [{ id: 7, version: 2, nda_version_id: 'v2', content_sha256: 'b'.repeat(64), accepted_at: '2026-12-26T14:42:00Z', dentist_id: 'd1', dentist_name: 'د. سلمى', ip: '10.0.0.1', app_version: '1.1.0 (2)', platform: 'ios' }] }
      }
      return { data: { id: 'v3', version: 3, title: 'اتفاقية', body_ar: 'نص', published_at: null, status: 'draft' } }
    })
    const api = createNdaHttpApi(request as unknown as DcRequest)

    const overview = await api.versions()
    expect(overview.dentistsCount).toBe(12)
    expect(overview.versions[0]).toMatchObject({ id: 'v2', status: 'current', acceptancesCount: 3, contentSha256: 'b'.repeat(64) })

    await api.createDraft({ title: 'اتفاقية', bodyAr: 'نص', bodyEn: null })
    expect(request).toHaveBeenLastCalledWith('/api/v1/admin/nda/versions', { method: 'POST', body: { title: 'اتفاقية', body_ar: 'نص', body_en: null } })
    await api.publish('v3')
    expect(request).toHaveBeenLastCalledWith('/api/v1/admin/nda/versions/v3/publish', { method: 'POST' })

    const rows = await api.acceptances({ versionId: 'v2', q: ' سلمى ' })
    expect(request).toHaveBeenLastCalledWith('/api/v1/admin/nda/acceptances', { query: { nda_version_id: 'v2', q: 'سلمى' } })
    expect(rows[0]).toMatchObject({ id: 7, dentistName: 'د. سلمى', appVersion: '1.1.0 (2)' })
    expect(acceptanceQuery({})).toEqual({})
  })

  it('tolerates missing fields', () => {
    expect(toVersion({ id: 'x', published_at: null })).toMatchObject({ status: 'draft', acceptancesCount: 0, bodyEn: null })
    expect(toAcceptance({}).dentistName).toBeNull()
  })

  it('exports acceptances with the Riyadh and UTC time', () => {
    const [row] = acceptanceCsvRows([toAcceptance({ id: 1, version: 2, accepted_at: '2026-12-26T14:42:00Z', dentist_name: 'د. سلمى', platform: 'android' })])
    expect(row![1]).toBe('2026-12-26T14:42:00Z')
    expect(row![0]).toContain('5:42')
    expect(row![7]).toBe('Android')
  })
})

describe('nda mock api', () => {
  it('keeps one draft, freezes published versions and makes the draft current on publish', async () => {
    const api = createNdaMocks(noWait)
    const before = await api.versions()
    expect(before.versions.map((v) => [v.version, v.status])).toEqual([[2, 'current'], [1, 'superseded']])

    const draft = await api.createDraft({ title: 'اتفاقية عدم الإفصاح', bodyAr: 'نص تجريبي جديد للإصدار الثالث', bodyEn: null })
    expect(draft).toMatchObject({ version: 3, status: 'draft' })
    await expect(api.createDraft({ title: 'أخرى', bodyAr: 'نص تجريبي آخر طويل', bodyEn: null })).rejects.toMatchObject({ code: 'nda_draft_exists' })
    await expect(api.updateDraft(before.versions[0]!.id, { title: 'x', bodyAr: 'y', bodyEn: null })).rejects.toMatchObject({ code: 'invalid_state' })

    await api.publish(draft.id)
    const after = await api.versions()
    expect(after.versions.map((v) => [v.version, v.status])).toEqual([[3, 'current'], [2, 'superseded'], [1, 'superseded']])
    expect(after.versions[0]!.acceptancesCount).toBe(0)

    const v2 = await api.acceptances({ versionId: before.versions[0]!.id })
    expect(v2.every((a) => a.version === 2)).toBe(true)
    expect((await api.acceptances({ q: 'سلمى' })).length).toBe(2)
  })
})
