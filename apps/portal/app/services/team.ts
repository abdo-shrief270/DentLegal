// Laravel client for «المشرفون والصلاحيات» (AdminTeamController, behind admin.team.manage). The normalisers are the
// only place that reads the payloads.
//
//   GET   /team                              → {data: {members: [row], roles: [{value, label, permissions: [{value, label}]}]}}
//   POST  /team/invitations {name, email, role} → 201 {data: row + invite_url}; 409 already_registered | already_invited
//   POST  /team/invitations/{id}/resend      → {data: {id, expires_at, invite_url}}
//   POST  /team/invitations/{id}/revoke      → {data: {id, status}}
//   PATCH /team/{user}/role {role}           → {data: row}; 403 cannot_change_self | last_super_admin
//   POST  /team/{user}/disable | enable      → {data: row}; 403 cannot_change_self | last_super_admin
//   row: {id, name, email, role, role_label, status, two_factor_enabled, last_login_at, is_self, invite_expired}
import type { AdminPermission, AdminRole, InviteDelivery } from '~/types/api'
import type { TeamApi, TeamMember, TeamMemberStatus, TeamRole } from '~/types/team'
import type { DcRequest } from './dc'
import { ADMIN_ROLE_LABELS, ADMIN_ROLES } from '~/utils/permissions'

const BASE = '/api/v1/admin/team'

type Raw = Record<string, unknown>
const obj = (v: unknown): Raw => (v && typeof v === 'object' && !Array.isArray(v) ? v as Raw : {})
const str = (v: unknown): string | null => (typeof v === 'string' ? v : null)
const role = (v: unknown): AdminRole => (ADMIN_ROLES.includes(v as AdminRole) ? v as AdminRole : 'auditor')
const STATUSES: TeamMemberStatus[] = ['invited', 'active', 'disabled']

export function toMember(raw: unknown): TeamMember {
  const r = obj(raw)
  const value = role(r.role)
  return {
    id: str(r.id) ?? '',
    name: str(r.name) ?? str(r.email) ?? '',
    email: str(r.email) ?? '',
    role: value,
    roleLabel: str(r.role_label) ?? ADMIN_ROLE_LABELS[value],
    status: STATUSES.includes(r.status as TeamMemberStatus) ? r.status as TeamMemberStatus : 'disabled',
    twoFactorEnabled: r.two_factor_enabled === true,
    lastLoginAt: str(r.last_login_at),
    isSelf: r.is_self === true,
    inviteExpired: r.invite_expired === true,
  }
}

export function toRole(raw: unknown): TeamRole {
  const r = obj(raw)
  const value = role(r.value)
  const permissions = Array.isArray(r.permissions) ? r.permissions.map(obj) : []
  return {
    value,
    label: str(r.label) ?? ADMIN_ROLE_LABELS[value],
    permissions: permissions.map((p) => ({ value: (str(p.value) ?? '') as AdminPermission, label: str(p.label) ?? '' })),
  }
}

const delivery = (raw: unknown): InviteDelivery => ({ inviteUrl: str(obj(raw).invite_url) ?? undefined })

export function createTeamHttpApi(request: DcRequest): TeamApi {
  const data = async (path: string, options?: Parameters<DcRequest>[1]) => (await request<{ data: unknown }>(`${BASE}${path}`, options)).data
  return {
    async overview() {
      const d = obj(await data(''))
      return {
        members: (Array.isArray(d.members) ? d.members : []).map(toMember),
        roles: (Array.isArray(d.roles) ? d.roles : []).map(toRole),
      }
    },
    async invite(input) {
      const d = await data('/invitations', { method: 'POST', body: input })
      return { row: toMember(d), delivery: delivery(d) }
    },
    resendInvite: async (id) => delivery(await data(`/invitations/${id}/resend`, { method: 'POST' })),
    revokeInvite: async (id) => { await data(`/invitations/${id}/revoke`, { method: 'POST' }) },
    changeRole: async (id, value) => toMember(await data(`/${id}/role`, { method: 'PATCH', body: { role: value } })),
    setActive: async (id, active) => toMember(await data(`/${id}/${active ? 'enable' : 'disable'}`, { method: 'POST' })),
  }
}
