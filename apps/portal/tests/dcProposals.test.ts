import { beforeEach, describe, expect, it, vi } from 'vitest'
import { createDcMocks } from '~/mocks/dc'
import { createDcHttpApi, type DcRequest } from '~/services/dc'
import type { DcAdminApi } from '~/types/dc'
import { diffStats, wordDiff } from '~/utils/dcDiff'
import { localIsoDate } from '~/utils/dcRules'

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
  const pendingOf = async (code: string) => (await api.listProposals('pending')).find((p) => p.template.code === code)!

  it('lists by status, newest first, with one item per block and language', async () => {
    const pending = await api.listProposals('pending')
    expect(pending.map((p) => p.template.code)).toEqual(['MOD-LA-GENERAL', 'ENDO-RCT', 'OS-WISDOM'])
    expect(pending[0]).not.toHaveProperty('items')
    expect(pending.map((p) => p.itemsCount)).toEqual([1, 4, 4])
    expect((await api.listProposals('accepted')).map((p) => p.resultVersionId)).toEqual(['dc-tpl-os-wisdom-v2'])
    expect(await api.listProposals('rejected')).toHaveLength(1)

    const detail = await api.getProposal(pending[1]!.id)
    expect(detail.items).toHaveLength(detail.itemsCount)
    expect(detail.items[0]).toMatchObject({ blockKey: 'p1.s3', sectionOrdinal: 3, sectionType: 'risks', lang: 'ar', originalText: expect.stringContaining('كسر أداة داخل القناة') })
    expect(detail.items[0]!.proposedText).toContain('تغيّر لون السن')
    const ops = detail.items[0]!.diff!
    expect(ops.filter((o) => o.op !== 'insert').map((o) => o.text).join('')).toBe(detail.items[0]!.originalText)
  })

  it('accepts into a new draft copied from the latest version, publishing nothing, and reports content problems', async () => {
    const wisdom = await pendingOf('OS-WISDOM')
    const res = await api.acceptProposal(wisdom.id, '  ')
    expect(res.proposal).toMatchObject({ status: 'accepted', decisionNote: null, decidedBy: { name: expect.any(String) } })
    const draft = await api.getVersion(res.proposal.resultVersionId!)
    expect(draft).toMatchObject({ versionNo: 3, status: 'draft' })
    expect(draft.sections[1]!.bodyAr).toContain('نزف بسيط خلال أول 24 ساعة')
    expect(draft.sections[3]!.bodyEn).toContain('and smoking')
    // The rate the doctor wrote is a library content error in the draft, in both languages of section 2.
    expect(res.contentProblems.map((p) => [p.field, p.code])).toEqual([['sections.1.body_ar', 'percentage'], ['sections.1.body_en', 'percentage']])
    expect((await api.getTemplate(wisdom.template.id)).currentVersionNo).toBe(2)

    await expect(api.acceptProposal(wisdom.id, null)).rejects.toMatchObject({ code: 'proposal_not_pending', details: { status: 'accepted' } })
    await expect(api.rejectProposal(wisdom.id, 'x')).rejects.toMatchObject({ code: 'proposal_not_pending' })
  })

  it('changes only the language the doctor changed', async () => {
    const la = await pendingOf('MOD-LA-GENERAL')
    const res = await api.acceptProposal(la.id, null)
    expect(res.contentProblems).toEqual([])
    const draft = await api.getVersion(res.proposal.resultVersionId!)
    expect(draft.sections[1]!.bodyAr).toContain('إذا استمر الخدر حتى اليوم التالي')
    expect(draft.sections[1]!.bodyEn).toBe('Avoid eating and hot drinks until the numbness wears off, so you do not bite your lip or tongue.')
  })

  it('refuses to accept while the template has a draft, naming it', async () => {
    const endo = await pendingOf('ENDO-RCT')
    await expect(api.acceptProposal(endo.id, null)).rejects.toMatchObject({ code: 'version_draft_exists', details: { version_id: 'dc-tpl-endo-rct-v2' } })
    expect((await api.getProposal(endo.id)).status).toBe('pending')
  })

  it('refuses an outdated proposal when the sections moved, leaving no draft', async () => {
    const wisdom = await pendingOf('OS-WISDOM')
    const next = await api.newDraftVersion(wisdom.template.id)
    await api.saveSections(next.id, { sections: [next.sections[1]!, next.sections[0]!, ...next.sections.slice(2)] })
    await api.publishVersion(next.id, { clinicalReviewer: 'د. مراجع', legalReviewer: 'أ. مراجع', approvedOn: localIsoDate(new Date()) })
    const before = (await api.getTemplate(wisdom.template.id)).versions.length

    await expect(api.acceptProposal(wisdom.id, null)).rejects.toMatchObject({ code: 'proposal_outdated', details: { block_key: 'p1.s2' } })
    expect((await api.getTemplate(wisdom.template.id)).versions).toHaveLength(before)
    expect((await api.getProposal(wisdom.id)).status).toBe('pending')
  })

  it('rejects with or without a note, as the server does (the page asks for one)', async () => {
    const [a, b] = await api.listProposals('pending')
    await expect(api.rejectProposal(a!.id, 'x'.repeat(501))).rejects.toMatchObject({ code: 'validation_failed' })
    expect(await api.rejectProposal(a!.id, ' الصياغة الحالية كافية. ')).toMatchObject({ status: 'rejected', decisionNote: 'الصياغة الحالية كافية.', resultVersionId: null })
    expect(await api.rejectProposal(b!.id, null)).toMatchObject({ status: 'rejected', decisionNote: null })
  })
})

describe('Dental Consent HTTP client: change proposals', () => {
  // The shapes of TemplateProposals::summary and ::detail (apps/api/tests/Feature/Consent/TemplateProposalTest.php).
  const summary = {
    id: 'pr1', status: 'pending', template: { id: 't1', code: 'TEST-POLICY', title_ar: 'إقرار', title_en: 'Consent' }, version: { id: 'v1', version_no: 1 },
    items_count: 2, note: 'اقتراح تجريبي', proposed_by: { id: 'd1', name: 'د. طبيب تجريبي' }, created_at: '2026-12-18T10:00:00Z',
    decided_by: null, decided_at: null, decision_note: null, result_version_id: null,
  }
  const item = {
    block_key: 'p1.s1', section_id: 's1', section_ordinal: 1, section_type: 'description', lang: 'en',
    original_text: 'Tooth {{tooth}} will be treated with care.', proposed_text: 'Tooth {{tooth}} will be treated over two visits.',
    diff: [{ op: 'equal', text: 'Tooth {{tooth}} will be treated ' }, { op: 'delete', text: 'with care.' }, { op: 'insert', text: 'over two visits.' }],
  }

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

  it('lists by status and maps the summary', async () => {
    const { api, calls } = fake({ 'GET /api/v1/admin/dc/proposals': { data: [summary], meta: { next_cursor: null } } })
    const [p] = await api.listProposals('pending')
    expect(calls[0]!.options?.query).toEqual({ status: 'pending', per_page: '100' })
    expect(p).toEqual({
      id: 'pr1', status: 'pending', template: { id: 't1', code: 'TEST-POLICY', titleAr: 'إقرار', titleEn: 'Consent' }, baseVersion: { id: 'v1', versionNo: 1 },
      doctor: { id: 'd1', name: 'د. طبيب تجريبي' }, note: 'اقتراح تجريبي', itemsCount: 2,
      submittedAt: '2026-12-18T10:00:00Z', decidedAt: null, decidedBy: null, decisionNote: null, resultVersionId: null,
    })
  })

  it('reads the detail items with the server diff', async () => {
    const { api } = fake({ 'GET /api/v1/admin/dc/proposals/pr1': { data: { ...summary, items: [item, { ...item, lang: 'ar', diff: undefined }] } } })
    const p = await api.getProposal('pr1')
    expect(p.items[0]).toEqual({
      blockKey: 'p1.s1', sectionId: 's1', sectionOrdinal: 1, sectionType: 'description', lang: 'en',
      originalText: 'Tooth {{tooth}} will be treated with care.', proposedText: 'Tooth {{tooth}} will be treated over two visits.', diff: item.diff,
    })
    expect(p.items[1]).toMatchObject({ lang: 'ar', diff: null })
  })

  it('accepts with an optional note and returns the detail and the content problems', async () => {
    const { api, calls } = fake({
      'POST /api/v1/admin/dc/proposals/pr1/accept': {
        data: { ...summary, status: 'accepted', result_version_id: 'v9', decided_by: { id: 'a1', name: 'م. مدير' }, items: [item] },
        meta: { content_problems: [{ field: 'sections.0.body_en', code: 'percentage', message: 'نسبة' }] },
      },
    })
    const res = await api.acceptProposal('pr1', '  ')
    expect(calls[0]!.options).toMatchObject({ method: 'POST', body: { note: null } })
    expect(res.proposal).toMatchObject({ status: 'accepted', resultVersionId: 'v9', decidedBy: { id: 'a1', name: 'م. مدير' }, items: [expect.objectContaining({ blockKey: 'p1.s1' })] })
    expect(res.contentProblems).toEqual([{ field: 'sections.0.body_en', code: 'percentage', message: 'نسبة' }])
  })

  it('rejects with the trimmed note', async () => {
    const { api, calls } = fake({ 'POST /api/v1/admin/dc/proposals/pr1/reject': { data: { ...summary, status: 'rejected', decision_note: 'لا', items: [] } } })
    const p = await api.rejectProposal('pr1', ' لا ')
    expect(calls[0]!.options?.body).toEqual({ note: 'لا' })
    expect(p).toMatchObject({ status: 'rejected', decisionNote: 'لا' })
  })
})
