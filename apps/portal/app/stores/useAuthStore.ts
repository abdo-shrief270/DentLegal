import { defineStore } from 'pinia'
import type { AdminPermission, Role, SessionUser } from '~/types/api'
import { hasPermission } from '~/utils/permissions'

// A non-secret hint that this browser signed in before. Without it there can be no session cookie worth checking, so
// the sign-in page skips the /user probe (and the 401 it would log in the console). The cookie stays the only proof.
const HINT = 'dl-had-session'
function readHint(): boolean {
  try { return localStorage.getItem(HINT) === '1' } catch { return true }
}
function writeHint(on: boolean) {
  try { if (on) localStorage.setItem(HINT, '1'); else localStorage.removeItem(HINT) } catch { /* storage blocked: keep probing */ }
}

/** Session state for the dashboard. The session itself is an httpOnly cookie (Sanctum); this store only mirrors the user. */
export const useAuthStore = defineStore('auth', () => {
  const api = useApi()
  const user = ref<SessionUser | null>(null)
  const loaded = ref(false)

  const role = computed<Role | null>(() => user.value?.role ?? null)
  const homePath = computed(() => (role.value === 'admin' ? '/admin' : '/lawyer'))
  const permissions = computed<AdminPermission[]>(() => user.value?.permissions ?? [])
  /** Hides what the session can't open; the API enforces the same permissions regardless. */
  const can = (permission: AdminPermission | undefined) => hasPermission(permissions.value, permission)

  async function load() {
    if (loaded.value) return
    user.value = readHint() ? await api.auth.currentUser() : null
    writeHint(user.value !== null)
    loaded.value = true
  }

  async function login(email: string, password: string) {
    return api.auth.login(email, password)
  }

  async function verifyTwoFactor(input: { code?: string; recoveryCode?: string }) {
    user.value = await api.auth.twoFactorChallenge(input)
    writeHint(true)
    loaded.value = true
  }

  function setUser(value: SessionUser) {
    user.value = value
    writeHint(true)
    loaded.value = true
  }

  async function logout() {
    await api.auth.logout()
    user.value = null
    writeHint(false)
  }

  return { user, loaded, role, homePath, permissions, can, load, login, verifyTwoFactor, setUser, logout }
})
