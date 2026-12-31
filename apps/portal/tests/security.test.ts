import { describe, expect, it, vi } from 'vitest'
import { createSecurityMocks, seedSecurityEvents } from '~/mocks/security'
import type { DcRequest } from '~/services/dc'
import { createSecurityHttpApi, toEvent, toHealth, toSummary } from '~/services/security'
import { ADMIN_NAV } from '~/utils/nav'
import { describeEvent, EVENT_LABELS, eventLabel, eventLink, eventQuery, roleLabel, SEVERITY } from '~/utils/security'

const noWait = () => Promise.resolve()

describe('security helpers', () => {
  it('builds the API query without empty filters', () => {
    expect(eventQuery({})).toEqual({})
    expect(eventQuery({ type: 'account_locked', severity: 'high', from: '2026-12-01', to: null, page: 1 })).toEqual({ type: 'account_locked', severity: 'high', from: '2026-12-01' })
    expect(eventQuery({ page: 3 })).toEqual({ page: '3' })
  })

  it('labels every backend event type and falls back to the raw type', () => {
    expect(Object.keys(EVENT_LABELS)).toHaveLength(12)
    expect(eventLabel('account_locked')).toContain('إيقاف مؤقت')
    expect(eventLabel('something_new')).toBe('something_new')
    expect(Object.keys(SEVERITY)).toEqual(['high', 'medium', 'low'])
    expect(roleLabel('clinic_staff')).toBe('موظف عيادة')
    expect(roleLabel(null)).toBe('—')
  })

  it('describes the details in Arabic, never as raw JSON', () => {
    expect(describeEvent({ type: 'account_locked', details: { surface: 'portal', level: 2, lock_minutes: 10, known_account: false } }))
      .toBe('إيقاف 10 دقيقة · المرة 2 · البوابة · حساب غير موجود')
    expect(describeEvent({ type: 'code_brute_force', details: { kind: 'activation', scope: 'ip', failures: 5, window_minutes: 10 } }))
      .toBe('رمز تفعيل الطبيب · 5 محاولات خلال 10 دقائق · من عنوان واحد')
    expect(describeEvent({ type: 'ai_usage_spike', details: { period: 'day', credits: 1600, threshold: 1500, requests: 40 } })).toContain('24 ساعة')
    expect(describeEvent({ type: 'admin_role_changed', details: { action: 'invitation.created', role: 'admin' } })).toBe('invitation.created · الدور: مدير')
    expect(describeEvent({ type: 'content_published', details: {} })).toBe('—')
  })

  it('links events to the page where the admin acts', () => {
    expect(eventLink({ type: 'ai_usage_spike', user: { id: 'u1', name: null, role: 'dentist' } })).toEqual({ to: '/admin/dentists/u1', label: 'سجل النقاط' })
    expect(eventLink({ type: 'ai_usage_spike', user: null })?.to).toBe('/admin/ai-runs')
    expect(eventLink({ type: 'account_locked', user: { id: 'a1', name: null, role: 'admin' } })).toBeNull()
    expect(eventLink({ type: 'new_device', user: null })).toBeNull()
  })

  it('has its own page in the admin navigation', () => {
    expect(ADMIN_NAV.flatMap((g) => g.items).find((i) => i.to === '/admin/security')?.label).toBe('الأمان والمراقبة')
  })
})

describe('security http client', () => {
  it('maps events, summary and health and sends the API names', async () => {
    const request = vi.fn(async (path: string) => {
      if (path.endsWith('/events')) {
        return { data: [{ id: 7, type: 'account_locked', severity: 'medium', user: { id: 'u1', name: 'د. تجريبي', role: 'dentist' }, ip: '10.0.0.1', details: { level: 1 }, created_at: '2026-12-28T08:00:00Z' }],
          meta: { page: 2, per_page: 50, total: 51, last_page: 2 } }
      }
      if (path.endsWith('/summary')) {
        return { data: { last_24h: { total: 3, high: 1, medium: 1, low: 1 }, last_7d: { total: 9, high: 2, medium: 4, low: 3 }, by_type_7d: { account_locked: 4 }, types: [{ value: 'account_locked', label: 'x', severity: 'medium' }] } }
      }
      return { data: { status: 'fail', checks: { db: 'ok', redis: 'fail' }, checked_at: '2026-12-28T08:00:00Z' } }
    })
    const api = createSecurityHttpApi(request as unknown as DcRequest)

    const page = await api.events({ severity: 'medium', page: 2 })
    expect(request).toHaveBeenCalledWith('/api/v1/admin/security/events', { query: { severity: 'medium', page: '2' } })
    expect(page).toMatchObject({ page: 2, lastPage: 2, total: 51 })
    expect(page.events[0]).toEqual({ id: 7, type: 'account_locked', severity: 'medium', user: { id: 'u1', name: 'د. تجريبي', role: 'dentist' }, ip: '10.0.0.1', details: { level: 1 }, createdAt: '2026-12-28T08:00:00Z' })

    const summary = await api.summary()
    expect(summary.last24h).toEqual({ total: 3, high: 1, medium: 1, low: 1 })
    expect(summary.byType7d).toEqual({ account_locked: 4 })

    expect(await api.health()).toEqual({ status: 'fail', checks: { db: 'ok', redis: 'fail' }, checkedAt: '2026-12-28T08:00:00Z' })
  })

  it('normalises odd payloads safely', () => {
    expect(toEvent({ id: '3', severity: 'critical', details: 'x' })).toMatchObject({ id: 3, severity: 'low', user: null, details: {} })
    expect(toSummary(null).last7d).toEqual({ total: 0, high: 0, medium: 0, low: 0 })
    expect(toHealth({ status: 'ok', checks: { db: 'weird' } })).toMatchObject({ status: 'ok', checks: { db: 'fail' } })
  })
})

describe('security mocks', () => {
  const now = Date.parse('2026-12-28T09:00:00Z')

  it('filter, page and count like the server', async () => {
    const api = createSecurityMocks(noWait, now)
    const all = await api.events()
    expect(all.total).toBe(seedSecurityEvents(now).length)
    expect(all.events.map((e) => e.createdAt)).toEqual([...all.events.map((e) => e.createdAt)].sort().reverse())

    const high = await api.events({ severity: 'high' })
    expect(high.events.every((e) => e.severity === 'high')).toBe(true)
    expect((await api.events({ type: 'new_device' })).total).toBe(1)
    expect((await api.events({ from: '2026-12-28' })).total).toBe(3) // since midnight in Riyadh
    expect((await api.events({ from: '2026-12-27', to: '2026-12-27' })).total).toBe(1)

    const summary = await api.summary()
    expect(summary.last24h.total).toBe(3)
    expect(summary.last7d.total).toBe(Object.values(summary.byType7d).reduce((a, b) => a + b, 0))
    expect(summary.types).toHaveLength(12)
    expect((await api.health()).status).toBe('ok')
  })
})
