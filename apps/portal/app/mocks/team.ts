// Fake /api/v1/admin/team routes for mock mode, with the server's rules (AdminTeamController, ChangeAdminRole):
// not yourself, never the last active super admin. Synthetic people only.
import type { AdminRole, SessionUser } from '~/types/api'
import { ApiError } from '~/types/client'
import type { TeamApi, TeamMember } from '~/types/team'
import { ADMIN_PERMISSION_LABELS, ADMIN_ROLE_LABELS, ADMIN_ROLES, ROLE_PERMISSIONS } from '~/utils/permissions'

const clone = <T>(value: T): T => JSON.parse(JSON.stringify(value)) as T

export function createTeamMocks(users: SessionUser[], me: () => SessionUser, wait: (ms?: number) => Promise<void>): TeamApi {
  const members: TeamMember[] = users.filter((u) => u.role === 'admin' && u.adminRole).map((u, i) => ({
    id: u.id, name: u.name, email: u.email, role: u.adminRole!, roleLabel: ADMIN_ROLE_LABELS[u.adminRole!], status: 'active',
    twoFactorEnabled: true, lastLoginAt: new Date(Date.now() - (i + 1) * 3_600_000).toISOString(), isSelf: false, inviteExpired: false,
  }))
  let seq = 1
  const rows = () => members.map((m) => ({ ...m, isSelf: m.id === me().id }))
  const find = (id: string) => {
    const m = members.find((x) => x.id === id && x.status !== 'invited')
    if (!m) throw new ApiError('not_found', 'العنصر المطلوب غير موجود.')
    return m
  }
  const guard = (m: TeamMember) => {
    if (m.id === me().id) throw new ApiError('cannot_change_self', 'لا يمكنك تغيير دورك أو إيقاف حسابك.')
    const others = members.filter((x) => x.id !== m.id && x.role === 'super_admin' && x.status === 'active').length
    if (m.role === 'super_admin' && m.status === 'active' && others === 0) {
      throw new ApiError('last_super_admin', 'لا يمكن إيقاف آخر مشرف عام أو تغيير دوره. أضف مشرفًا عامًا آخر أولًا.')
    }
  }
  const sync = (m: TeamMember) => {
    const user = users.find((u) => u.id === m.id)
    if (user) Object.assign(user, { adminRole: m.role, permissions: ROLE_PERMISSIONS[m.role], subtitle: m.roleLabel })
  }

  return {
    async overview() {
      await wait()
      return clone({
        members: rows(),
        roles: ADMIN_ROLES.map((value) => ({
          value, label: ADMIN_ROLE_LABELS[value], permissions: ROLE_PERMISSIONS[value].map((p) => ({ value: p, label: ADMIN_PERMISSION_LABELS[p] })),
        })),
      })
    },
    async invite({ name, email, role }) {
      await wait()
      if (members.some((m) => m.email.toLowerCase() === email.trim().toLowerCase())) throw new ApiError('already_registered', 'هذا البريد مسجّل لحساب قائم.')
      const token = `demo-admin-${seq++}`
      const row: TeamMember = {
        id: `inv-admin-${seq}`, name, email: email.trim().toLowerCase(), role, roleLabel: ADMIN_ROLE_LABELS[role], status: 'invited',
        twoFactorEnabled: false, lastLoginAt: null, isSelf: false, inviteExpired: false,
      }
      members.unshift(row)
      return { row: clone(row), delivery: { inviteUrl: `${globalThis.location?.origin ?? ''}/invite/${token}` } }
    },
    async resendInvite(id) {
      await wait()
      return { inviteUrl: `${globalThis.location?.origin ?? ''}/invite/demo-admin-${id}` }
    },
    async revokeInvite(id) {
      await wait()
      const i = members.findIndex((m) => m.id === id && m.status === 'invited')
      if (i >= 0) members.splice(i, 1)
    },
    async changeRole(id, role: AdminRole) {
      await wait()
      const m = find(id)
      if (m.role !== role) {
        guard(m)
        Object.assign(m, { role, roleLabel: ADMIN_ROLE_LABELS[role] })
        sync(m)
      }
      return clone({ ...m, isSelf: false })
    },
    async setActive(id, active) {
      await wait()
      const m = find(id)
      if (!active) guard(m)
      else if (m.id === me().id) throw new ApiError('cannot_change_self', 'لا يمكنك إيقاف حسابك.')
      m.status = active ? 'active' : 'disabled'
      return clone({ ...m, isSelf: false })
    },
  }
}
