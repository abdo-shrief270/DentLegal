import { beforeEach, describe, expect, it, vi } from 'vitest'
import { createDcMocks } from '~/mocks/dc'
import { createDcHttpApi, type DcRequest } from '~/services/dc'
import type { DcAdminApi } from '~/types/dc'
import { diffStats, wordDiff } from '~/utils/dcDiff'

describe('word diff', () => {
  it('marks replaced, added and removed words and keeps the rest', () => {
    const ops = wordDiff('- ألم مؤقت بعد الجلسة.\n- كسر أداة.', '- ألم مؤقت بعد الجلسة لمدة يومين.\n- كسر أداة.')
    expect(ops.filter((o) => o.op !== 'equal')).toEqual([{ op: 'delete', text: 'الجلسة.' }, { op: 'insert', text: 'الجلسة لمدة يومين.' }])
    expect(ops.filter((o) => o.op !== 'insert').map((o) => o.text).join('')).toBe('- ألم مؤقت بعد الجلسة.\n- كسر أداة.')
    expect(ops.filter((o) => o.op !== 'delete').map((o) => o.text).join('')).toBe('- ألم مؤقت بعد الجلسة لمدة يومين.\n- كسر أداة.')
    expect(diffStats(ops)).toEqual({ inserted: 3, deleted: 1 })
  })

  it('shows a new bullet as one inserted line, and rebuilds both texts', () => {
    const before = '- Swelling.\n- Dry socket.\n- Numbness.'
    const after = '- Swelling for days.\n- Dry socket.\n- Minor bleeding.\n- Numbness.'
    const ops = wordDiff(before, after)
    expect(ops.filter((o) => o.op === 'insert').map((o) => o.text)).toEqual(['Swelling for days.', '- Minor bleeding.\n'])
    expect(ops.filter((o) => o.op !== 'insert').map((o) => o.text).join('')).toBe(before)
    expect(ops.filter((o) => o.op !== 'delete').map((o) => o.text).join('')).toBe(after)
    const removedLast = wordDiff('a\nb', 'a')
    expect(removedLast.filter((o) => o.op !== 'insert').map((o) => o.text).join('')).toBe('a\nb')
    expect(removedLast.filter((o) => o.op !== 'delete').map((o) => o.text).join('')).toBe('a')
  })

  it('handles an added block and identical text', () => {
    expect(wordDiff('', 'New block.')).toEqual([{ op: 'insert', text: 'New block.' }])
    expect(wordDiff('Same text', 'Same text')).toEqual([{ op: 'equal', text: 'Same text' }])
    expect(wordDiff('Gone', '')).toEqual([{ op: 'delete', text: 'Gone' }])
  })
})

describe('Dental Consent fake API: change proposals', () => {
  let api: DcAdminApi
  beforeEach(() => { api = createDcMocks(() => Promise.resolve()) })

  it('lists by status, the queue oldest first, with the original text of each block', async () => {
    const pending = await api.listProposals('pending')
    expect(pending.map((p) => p.template.code)).toEqual(['OS-WISDOM', 'ENDO-RCT', 'GENERAL-TREATMENT'])
    expect(pending.every((p) => p.status === 'pending' && p.consent?.number.startsWith('DC-2026-'))).toBe(true)
    expect(pending[0]).not.toHaveProperty('blocks')
    expect((await api.listProposals('accepted')).map((p) => p.resultVersionId)).toEqual(['dc-tpl-os-wisdom-v2'])
    expect(await api.listProposals('rejected')).toHaveLength(1)

    const detail = await api.getProposal(pending[1]!.id)
    expect(detail.blocksCount).toBe(detail.blocks.length)
    expect(detail.blocks[0]).toMatchObject({ key: 'p1.s3', change: 'modified', sectionType: 'risks', originalAr: expect.stringContaining('كسر أداة داخل القناة') })
    expect(detail.blocks[0]!.proposedAr).toContain('تغيّر لون السن')
  })

  it('accepts into a new draft version with the proposed text, publishing nothing', async () => {
    const [wisdom] = await api.listProposals('pending')
    const res = await api.acceptProposal(wisdom!.id, '  ')
    expect(res.version).toMatchObject({ templateId: wisdom!.template.id, versionNo: 3, status: 'draft' })
    expect(res.proposal).toMatchObject({ status: 'accepted', decisionNote: null, resultVersionId: res.version.id, decidedBy: { name: expect.any(String) } })

    const draft = await api.getVersion(res.version.id)
    expect(draft.sections.find((s) => s.sectionType === 'risks')!.bodyAr).toContain('نزف بسيط خلال أول 24 ساعة')
    const added = draft.sections.findIndex((s) => s.bodyEn.startsWith('Tell the dentist'))
    expect(draft.sections[added]).toMatchObject({ sectionType: 'general', editPolicy: 'editable', mandatory: false })
    expect(draft.sections[added + 1]!.sectionType).toBe('patient_ack')
    const tpl = await api.getTemplate(wisdom!.template.id)
    expect(tpl.currentVersionNo).toBe(2)

    await expect(api.acceptProposal(wisdom!.id, null)).rejects.toMatchObject({ code: 'proposal_decided' })
    expect((await api.listProposals('pending')).map((p) => p.id)).not.toContain(wisdom!.id)
  })

  it('refuses to accept while the template has a draft, naming it', async () => {
    const endo = (await api.listProposals('pending')).find((p) => p.template.code === 'ENDO-RCT')!
    await expect(api.acceptProposal(endo.id, null)).rejects.toMatchObject({ code: 'version_draft_exists', details: { version_id: 'dc-tpl-endo-rct-v2' } })
    expect((await api.getProposal(endo.id)).status).toBe('pending')
  })

  it('rejects only with a note', async () => {
    const [p] = await api.listProposals('pending')
    await expect(api.rejectProposal(p!.id, '   ')).rejects.toMatchObject({ code: 'validation_failed', details: { fields: { note: [expect.any(String)] } } })
    const done = await api.rejectProposal(p!.id, 'الصياغة الحالية كافية.')
    expect(done).toMatchObject({ status: 'rejected', decisionNote: 'الصياغة الحالية كافية.', resultVersionId: null })
  })
})

describe('Dental Consent HTTP client: change proposals', () => {
  const row = {
    id: 'pr1', status: 'pending', template: { id: 't1', code: 'ENDO-RCT', title_ar: 'إقرار', title_en: 'Consent' }, base_version: { id: 'v1', version_no: 1 },
    consent: { id: 'c1', number: 'DC-2026-000001' }, doctor: { id: 'd1', name: 'د. تجريبي' }, clinic: null, note: 'n', blocks_count: 1,
    submitted_at: '2026-12-18T10:00:00Z', decided_at: null, decided_by: null, decision_note: null, result_version_id: null,
  }
  const block = { key: 'p1.s3', section_id: 's3', section_type: 'risks', edit_policy: 'editable', change: 'modified', original: { ar: 'أ', en: 'a' }, proposed: { ar: 'ب', en: 'b' }, reason: null }

  function fake(responses: Record<string, unknown>) {
    const calls: { path: string; options: Parameters<DcRequest>[1] }[] = []
    const request = vi.fn(async (path: string, options?: Parameters<DcRequest>[1]) => {
      calls.push({ path, options })
      const key = `${options?.method ?? 'GET'} ${path}`
      if (!(key in responses)) throw new Error(`unexpected ${key}`)
      return responses[key]
    }) as unknown as DcRequest
    return { api: createDcHttpApi(request), calls }
  }

  it('lists by status and maps rows', async () => {
    const { api, calls } = fake({ 'GET /api/v1/admin/dc/proposals': { data: [row], meta: { next_cursor: null } } })
    const [p] = await api.listProposals('pending')
    expect(calls[0]!.options?.query).toEqual({ status: 'pending' })
    expect(p).toEqual({
      id: 'pr1', status: 'pending', template: { id: 't1', code: 'ENDO-RCT', titleAr: 'إقرار', titleEn: 'Consent' }, baseVersion: { id: 'v1', versionNo: 1 },
      consent: { id: 'c1', number: 'DC-2026-000001' }, doctor: { id: 'd1', name: 'د. تجريبي' }, clinic: null, note: 'n', blocksCount: 1,
      submittedAt: '2026-12-18T10:00:00Z', decidedAt: null, decidedBy: null, decisionNote: null, resultVersionId: null,
    })
  })

  it('reads the detail with both texts per block, nested or flat', async () => {
    const flat = { key: 'x1', change: 'added', original_ar: '', original_en: '', proposed_ar: 'ج', proposed_en: 'c' }
    const { api } = fake({ 'GET /api/v1/admin/dc/proposals/pr1': { data: { ...row, blocks_count: undefined, created_at: 'x', submitted_at: undefined, blocks: [block, flat] } } })
    const p = await api.getProposal('pr1')
    expect(p.submittedAt).toBe('x')
    expect(p.blocksCount).toBe(2)
    expect(p.blocks).toEqual([
      { key: 'p1.s3', sectionId: 's3', sectionType: 'risks', editPolicy: 'editable', change: 'modified', originalAr: 'أ', originalEn: 'a', proposedAr: 'ب', proposedEn: 'b', reason: null },
      { key: 'x1', sectionId: null, sectionType: null, editPolicy: null, change: 'added', originalAr: '', originalEn: '', proposedAr: 'ج', proposedEn: 'c', reason: null },
    ])
  })

  it('accepts with an optional note and returns the new draft', async () => {
    const { api, calls } = fake({
      'POST /api/v1/admin/dc/proposals/pr1/accept': { data: { proposal: { ...row, status: 'accepted', result_version_id: 'v9', blocks: [block] }, version: { id: 'v9', template_id: 't1', version_no: 3, status: 'draft' } } },
    })
    const res = await api.acceptProposal('pr1', '  ')
    expect(calls[0]!.options).toMatchObject({ method: 'POST', body: { note: null } })
    expect(res.version).toEqual({ id: 'v9', templateId: 't1', versionNo: 3, status: 'draft' })
    expect(res.proposal).toMatchObject({ status: 'accepted', resultVersionId: 'v9', blocks: [expect.objectContaining({ key: 'p1.s3' })] })
  })

  it('rejects with the trimmed note', async () => {
    const { api, calls } = fake({ 'POST /api/v1/admin/dc/proposals/pr1/reject': { data: { ...row, status: 'rejected', decision_note: 'لا', blocks: [] } } })
    const p = await api.rejectProposal('pr1', ' لا ')
    expect(calls[0]!.options?.body).toEqual({ note: 'لا' })
    expect(p).toMatchObject({ status: 'rejected', decisionNote: 'لا' })
  })
})
