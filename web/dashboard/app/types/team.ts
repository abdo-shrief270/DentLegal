// «المشرفون والصلاحيات» (docs/admin-guide-ar.md): the admin accounts, their roles and open admin invitations.
import type { AdminPermission, AdminRole, InviteDelivery } from './api'

export type TeamMemberStatus = 'invited' | 'active' | 'disabled'

export interface TeamMember {
  /** The user id, or the invitation id of an `invited` row. */
  id: string
  name: string
  email: string
  role: AdminRole
  roleLabel: string
  status: TeamMemberStatus
  twoFactorEnabled: boolean
  lastLoginAt: string | null
  isSelf: boolean
  inviteExpired: boolean
}

export interface TeamRole {
  value: AdminRole
  label: string
  permissions: { value: AdminPermission; label: string }[]
}

export interface TeamOverview {
  members: TeamMember[]
  roles: TeamRole[]
}

export interface TeamApi {
  overview(): Promise<TeamOverview>
  invite(input: { name: string; email: string; role: AdminRole }): Promise<{ row: TeamMember; delivery: InviteDelivery }>
  resendInvite(invitationId: string): Promise<InviteDelivery>
  revokeInvite(invitationId: string): Promise<void>
  /** A change that takes permissions away signs the account out everywhere (server side). */
  changeRole(userId: string, role: AdminRole): Promise<TeamMember>
  setActive(userId: string, active: boolean): Promise<TeamMember>
}
