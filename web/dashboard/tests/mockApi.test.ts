import { beforeEach, describe, expect, it, vi } from 'vitest'
import { createMockApi } from '~/mocks/api'
import type { DashboardApi } from '~/types/client'

describe('fake API', () => {
  let api: DashboardApi

  beforeEach(async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true })
    api = createMockApi()
  })

  async function signIn(email: string) {
    await api.auth.login(email, 'Demo@12345')
    return api.auth.twoFactorChallenge({ code: '123456' })
  }

  it('requires the second factor and rejects a wrong code', async () => {
    await api.auth.login('sara@dentlegal.test', 'Demo@12345')
    await expect(api.auth.twoFactorChallenge({ code: '000000' })).rejects.toMatchObject({ code: 'invalid_code' })
    await expect(api.auth.twoFactorChallenge({ code: '123456' })).resolves.toMatchObject({ role: 'lawyer' })
  })

  it('lets a lawyer claim, edit, save a version and approve', async () => {
    await signIn('sara@dentlegal.test')
    const [unclaimed] = await api.lawyer.listReviews('unclaimed')
    expect(unclaimed).toBeDefined()
    await api.lawyer.claim(unclaimed!.draftId)
    await expect(api.lawyer.claim(unclaimed!.draftId)).rejects.toMatchObject({ code: 'already_claimed' })

    const review = await api.lawyer.getReview(unclaimed!.draftId)
    const content = structuredClone(review.versions[0]!.content)
    content.sections[0]!.paragraphs[0]!.text = 'نص معدل'
    const saved = await api.lawyer.saveVersion(review.draftId, content, 'تعديل')
    expect(saved.versions).toHaveLength(2)
    expect(saved.versions[1]).toMatchObject({ authorType: 'lawyer', no: 2 })

    const approved = await api.lawyer.approve(review.draftId)
    expect(approved.status).toBe('approved')
    expect(approved.versions.at(-1)!.locked).toBe(true)
    await expect(api.lawyer.saveVersion(review.draftId, content, '')).rejects.toMatchObject({ code: 'invalid_state' })
  })

  it('publishing a reviewed version archives the previous active one', async () => {
    await signIn('noura@dentlegal.test')
    const version = await api.admin.uploadVersion({
      sourceId: 'src-hppl', newSourceTitle: '', edition: 'الإصدار الرابع', effectiveFrom: null, fileName: 'law.pdf', extractionMethod: 'auto',
    })
    expect(version.status).toBe('processing')
    await vi.advanceTimersByTimeAsync(6500)
    await api.admin.publishVersion(version.id)
    const source = (await api.admin.listSources()).find((s) => s.id === 'src-hppl')!
    expect(source.versions.filter((v) => v.status === 'active').map((v) => v.id)).toEqual([version.id])
    expect(source.versions.find((v) => v.id === 'ver-hppl-3')!.status).toBe('archived')
  })

  it('runs a batch of settings one after another and compares them all against the first', async () => {
    await signIn('noura@dentlegal.test')
    const configs = [{ model: 'claude-opus-5-5', effort: 'low', maxCostUsd: 3 }, { model: 'claude-opus-5-5', effort: 'high', maxCostUsd: 3 }, { model: 'claude-haiku-5-5', effort: 'low', maxCostUsd: 3 }]
    await expect(api.admin.startEvalBatch({ dataset: 'consult_v1', route: 'consult', limit: 10, configs: [configs[0]!, configs[0]!] })).rejects.toMatchObject({ code: 'eval_duplicate_config' })
    const runs = await api.admin.startEvalBatch({ dataset: 'consult_v1', route: 'consult', limit: 10, configs })
    expect(runs.map((r) => r.status)).toEqual(['queued', 'waiting', 'waiting'])
    await expect(api.admin.startEval({ dataset: 'consult_v1', route: 'retrieve', limit: null })).rejects.toMatchObject({ code: 'eval_running' })

    for (let i = 0; i < 3; i++) { await vi.advanceTimersByTimeAsync(5000); await api.admin.evals() }
    const done = (await api.admin.evals()).runs.filter((r) => r.batchId === runs[0]!.batchId)
    expect(done.map((r) => r.status)).toEqual(['succeeded', 'succeeded', 'succeeded'])

    const cmp = await api.admin.compareManyEvals(runs.map((r) => r.id))
    expect(cmp.runs.map((r) => r.id)).toEqual(runs.map((r) => r.id))
    expect(cmp.verdicts.map((v) => v.id)).toEqual([runs[1]!.id, runs[2]!.id])
    expect(cmp.verdicts[1]).toMatchObject({ isWorse: true })
    expect(cmp.verdicts[1]!.regressions).toContain('citation_validity')
  })

  it('cancels the runs of a batch that have not started', async () => {
    await signIn('noura@dentlegal.test')
    const runs = await api.admin.startEvalBatch({ dataset: 'consult_v1', route: 'consult', limit: 5, configs: [
      { model: 'claude-sonnet-5-5', effort: 'low', maxCostUsd: 1 }, { model: 'claude-sonnet-5-5', effort: 'medium', maxCostUsd: 1 }] })
    await expect(api.admin.cancelEvalBatch(runs[0]!.batchId!)).resolves.toEqual({ canceled: 1 })
    const after = (await api.admin.evals()).runs.find((r) => r.id === runs[1]!.id)!
    expect(after.status).toBe('canceled')
  })
})
