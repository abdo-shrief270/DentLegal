import { beforeEach, describe, expect, it, vi } from 'vitest'
import { createMockApi } from '~/mocks/api'
import type { DashboardApi } from '~/types/client'
import { ADMIN_NAV, navForPermissions, permissionForPath } from '../app/utils/nav'
import { ALL_ADMIN_PERMISSIONS, hasPermission, ROLE_PERMISSIONS } from '../app/utils/permissions'

const paths = (perms: readonly string[]) => navForPermissions(ADMIN_NAV, perms).flatMap(g => g.items.map(i => i.to))

describe('permission-based admin navigation', () => {
  it('gives every admin page a permission', () => {
    expect(ADMIN_NAV.flatMap(g => g.items).filter(i => !i.permission)).toEqual([])
  })

  it('shows a super admin every page, the team page included', () => {
    expect(paths(ROLE_PERMISSIONS.super_admin)).toEqual(ADMIN_NAV.flatMap(g => g.items.map(i => i.to)))
    expect(paths(ROLE_PERMISSIONS.super_admin)).toContain('/admin/team')
  })

  it('shows a content admin the content pages only', () => {
    expect(paths(ROLE_PERMISSIONS.content_admin)).toEqual([
      '/admin', '/admin/knowledge', '/admin/nda', '/admin/dc/templates', '/admin/dc/proposals', '/admin/dc/catalogue', '/admin/dc/import',
    ])
  })

  it('shows a finance admin accounts, credits and AI spend', () => {
    expect(paths(ROLE_PERMISSIONS.finance_admin)).toEqual(['/admin', '/admin/dentists', '/admin/lawyers', '/admin/addons', '/admin/ai-costs'])
  })

  it('shows support and auditor their areas and drops empty groups', () => {
    const support = paths(ROLE_PERMISSIONS.support_admin)
    expect(support).toEqual(expect.arrayContaining(['/admin/dentists', '/admin/dc/clinics', '/admin/feedback', '/admin/addons']))
    expect(support).not.toContain('/admin/team')
    expect(support).not.toContain('/admin/ai-runs')
    const auditor = navForPermissions(ADMIN_NAV, ROLE_PERMISSIONS.auditor)
    expect(auditor.flatMap(g => g.items.map(i => i.to))).toEqual(expect.arrayContaining(['/admin/dc/audit', '/admin/ai-runs', '/admin/ai-costs']))
    expect(auditor.map(g => g.id)).not.toContain('content')
    expect(auditor.map(g => g.id)).not.toContain('access')
  })

  it('shows nothing without permissions (a lawyer session)', () => {
    expect(navForPermissions(ADMIN_NAV, [])).toEqual([])
    expect(navForPermissions(ADMIN_NAV, undefined)).toEqual([])
  })

  it('finds the permission of a page from its sidebar item, child pages included', () => {
    expect(permissionForPath('/admin')).toBe('admin.access')
    expect(permissionForPath('/admin/dentists/42')).toBe('admin.accounts.view')
    expect(permissionForPath('/admin/dc/templates/versions/7')).toBe('admin.consent_library.manage')
    expect(permissionForPath('/admin/knowledge/abc')).toBe('admin.knowledge.manage')
    expect(permissionForPath('/admin/eval-questions')).toBe('admin.settings.manage')
    expect(permissionForPath('/admin/team')).toBe('admin.team.manage')
    expect(permissionForPath('/admin/some-new-page')).toBe('admin.access')
    expect(permissionForPath('/lawyer')).toBeUndefined()
    expect(hasPermission(ROLE_PERMISSIONS.content_admin, permissionForPath('/admin/dentists/42'))).toBe(false)
    expect(hasPermission([], undefined)).toBe(true)
  })

  it('mirrors the backend matrix: super admin has all, every role opens the portal', () => {
    expect(new Set(ROLE_PERMISSIONS.super_admin)).toEqual(new Set(ALL_ADMIN_PERMISSIONS))
    for (const perms of Object.values(ROLE_PERMISSIONS)) expect(perms).toContain('admin.access')
    expect(ROLE_PERMISSIONS.auditor.filter(p => p.endsWith('.manage'))).toEqual([])
  })
})

describe('fake team API', () => {
  let api: DashboardApi
  beforeEach(async () => {
    vi.useFakeTimers({ shouldAdvanceTime: true })
    api = createMockApi()
    await api.auth.login('noura@dentlegal.test', 'Demo@12345')
    await api.auth.twoFactorChallenge({ code: '123456' })
  })

  it('carries the role and permissions in the session', async () => {
    const me = await api.auth.currentUser()
    expect(me).toMatchObject({ role: 'admin', adminRole: 'super_admin' })
    expect(me?.permissions).toContain('admin.team.manage')
  })

  it('refuses changing yourself and the last super admin, and invites with a role', async () => {
    const { members } = await api.team.overview()
    const self = members.find(m => m.isSelf)!
    await expect(api.team.changeRole(self.id, 'auditor')).rejects.toMatchObject({ code: 'cannot_change_self' })
    await expect(api.team.setActive(self.id, false)).rejects.toMatchObject({ code: 'cannot_change_self' })

    const content = members.find(m => m.role === 'content_admin')!
    await expect(api.team.changeRole(content.id, 'finance_admin')).resolves.toMatchObject({ role: 'finance_admin', roleLabel: 'مشرف المالية' })

    const { row, delivery } = await api.team.invite({ name: 'مشرف تجريبي', email: 'new.admin@dentlegal.test', role: 'auditor' })
    expect(row).toMatchObject({ status: 'invited', role: 'auditor' })
    expect(delivery.inviteUrl).toMatch(/\/invite\//)
  })
})
