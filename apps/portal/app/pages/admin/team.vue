<script setup lang="ts">
// «المشرفون والصلاحيات» (super admins): admin accounts, their roles, invitations. The server enforces the rules
// (not yourself, never the last super admin, audit, sign-out on downgrade); the page only explains them.
import type { AdminRole, InviteDelivery } from '~/types/api'
import type { TeamMember, TeamRole } from '~/types/team'
import { USER_STATUS } from '~/utils/labels'
import { ADMIN_ROLES, ROLE_PERMISSIONS } from '~/utils/permissions'

definePageMeta({ layout: 'panel' })
useHead({ title: 'المشرفون والصلاحيات — DentLegal' })

const api = useApi()
const toast = useToast()
const confirm = useConfirm()

const members = ref<TeamMember[]>([])
const roles = ref<TeamRole[]>([])
const loading = ref(true)
const inviteOpen = ref(false)
const inviting = ref(false)
const form = reactive<{ name: string; email: string; role: AdminRole }>({ name: '', email: '', role: 'content_admin' })
const emailValid = computed(() => /^[^\s@]+@[^\s@]+\.[^\s@]+$/.test(form.email.trim()))
const delivery = ref<InviteDelivery | null>(null)
const deliveryName = ref('')

const roleOptions = computed(() => (roles.value.length ? roles.value : ADMIN_ROLES.map((value) => ({ value, label: value, permissions: [] })))
  .map((r) => ({ value: r.value, label: r.label })))
const activeSupers = computed(() => members.value.filter((m) => m.role === 'super_admin' && m.status === 'active').length)
/** The UI mirror of the server rule: you, and the last active super admin, cannot be changed. */
const locked = (m: TeamMember) => m.isSelf || (m.role === 'super_admin' && m.status === 'active' && activeSupers.value <= 1)
const lockReason = (m: TeamMember) => (m.isSelf ? 'لا يمكنك تغيير دورك أو إيقاف حسابك.' : 'آخر مشرف عام: أضف مشرفًا عامًا آخر أولًا.')
const permissionCount = (role: AdminRole) => ROLE_PERMISSIONS[role].length

async function load() {
  loading.value = true
  try {
    const overview = await api.team.overview()
    members.value = overview.members
    roles.value = overview.roles
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
onMounted(load)

async function invite() {
  inviting.value = true
  try {
    const { row, delivery: d } = await api.team.invite({ name: form.name.trim(), email: form.email.trim(), role: form.role })
    members.value.unshift(row)
    inviteOpen.value = false
    delivery.value = d
    deliveryName.value = row.name
    Object.assign(form, { name: '', email: '', role: 'content_admin' })
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    inviting.value = false
  }
}

function changeRole(m: TeamMember, role: AdminRole) {
  if (role === m.role) return
  const label = roleOptions.value.find((r) => r.value === role)?.label ?? role
  const downgrade = ROLE_PERMISSIONS[m.role].some((p) => !ROLE_PERMISSIONS[role].includes(p))
  confirm.require({
    header: 'تغيير الدور',
    message: `سيصبح دور ${m.name}: ${label}.${downgrade ? ' سيفقد بعض الصلاحيات ويُسجَّل خروجه من كل الأجهزة فورًا.' : ''} يُسجَّل التغيير في سجل التدقيق.`,
    acceptProps: { label: 'تغيير الدور', severity: downgrade ? 'danger' : undefined },
    rejectProps: { label: 'إلغاء', severity: 'secondary', outlined: true },
    accept: async () => {
      try {
        Object.assign(m, await api.team.changeRole(m.id, role))
        toast.add({ severity: 'success', summary: 'تم تغيير الدور.', life: 3000 })
      } catch (e) {
        toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
      }
    },
  })
}

function toggle(m: TeamMember) {
  const activate = m.status === 'disabled'
  confirm.require({
    header: activate ? 'تفعيل الحساب' : 'إيقاف الحساب',
    message: activate ? `سيتمكن ${m.name} من الدخول مجددًا.` : `لن يتمكن ${m.name} من الدخول، ويُسجَّل خروجه من كل الأجهزة فورًا.`,
    acceptProps: { label: activate ? 'تفعيل' : 'إيقاف', severity: activate ? undefined : 'danger' },
    rejectProps: { label: 'إلغاء', severity: 'secondary', outlined: true },
    accept: async () => {
      try {
        Object.assign(m, await api.team.setActive(m.id, activate))
      } catch (e) {
        toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
      }
    },
  })
}

async function resend(m: TeamMember) {
  try {
    delivery.value = await api.team.resendInvite(m.id)
    deliveryName.value = m.name
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  }
}

async function revoke(m: TeamMember) {
  try {
    await api.team.revokeInvite(m.id)
    members.value = members.value.filter((x) => x.id !== m.id)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  }
}
</script>

<template>
  <div>
    <PanelTopbar title="المشرفون والصلاحيات" crumb="لوحة الإدارة">
      <template #actions>
        <MockDataBadge />
        <Button size="small" @click="inviteOpen = true"><AppIcon name="plus" :size="16" /> دعوة مشرف</Button>
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div class="card !p-0 overflow-hidden">
        <DataTable :value="members" :loading="loading" data-key="id" row-hover>
          <template #empty><div class="py-10 text-center muted">لا يوجد مشرفون.</div></template>
          <Column header="المشرف">
            <template #body="{ data }">
              <div class="font-semibold">{{ data.name }} <span v-if="data.isSelf" class="badge b-blue">أنت</span></div>
              <div class="text-xs muted"><span class="mono">{{ data.email }}</span></div>
            </template>
          </Column>
          <Column header="الدور" class="w-60">
            <template #body="{ data }">
              <span v-if="data.status === 'invited' || locked(data)" :title="data.status === 'invited' ? undefined : lockReason(data)" class="font-semibold">{{ data.roleLabel }}</span>
              <Select v-else :model-value="data.role" :options="roleOptions" option-label="label" option-value="value" size="small" class="w-full"
                :aria-label="`دور ${data.name}`" @update:model-value="(v: AdminRole) => changeRole(data, v)" />
            </template>
          </Column>
          <Column header="الحالة">
            <template #body="{ data }">
              <span class="badge" :class="USER_STATUS[data.status as TeamMember['status']].cls">{{ USER_STATUS[data.status as TeamMember['status']].label }}</span>
              <span v-if="data.inviteExpired" class="badge b-gray ms-1">منتهية</span>
            </template>
          </Column>
          <Column header="التحقق بخطوتين"><template #body="{ data }">{{ data.twoFactorEnabled ? 'مفعّل' : '—' }}</template></Column>
          <Column header="آخر دخول"><template #body="{ data }"><DualDate v-if="data.lastLoginAt" :value="data.lastLoginAt" with-time /><span v-else class="faint">—</span></template></Column>
          <Column header="" class="w-48">
            <template #body="{ data }">
              <div class="flex justify-end gap-1">
                <template v-if="data.status === 'invited'">
                  <Button size="small" text label="رابط جديد" @click="resend(data)" />
                  <Button size="small" text severity="danger" label="إلغاء الدعوة" @click="revoke(data)" />
                </template>
                <Button v-else size="small" text :disabled="locked(data)" :severity="data.status === 'disabled' ? undefined : 'danger'"
                  :label="data.status === 'disabled' ? 'تفعيل' : 'إيقاف'" @click="toggle(data)" />
              </div>
            </template>
          </Column>
        </DataTable>
      </div>

      <div class="grid gap-4 md:grid-cols-2 xl:grid-cols-3">
        <article v-for="r in roles" :key="r.value" class="card flex flex-col gap-2">
          <div class="flex items-center justify-between gap-2">
            <b>{{ r.label }}</b>
            <span class="badge b-gray"><span class="mono">{{ r.value }}</span></span>
          </div>
          <div class="text-xs muted">{{ permissionCount(r.value) }} صلاحية</div>
          <ul class="m-0 flex flex-col gap-1 ps-4 text-[13px]">
            <li v-for="p in r.permissions" :key="p.value">{{ p.label }}</li>
          </ul>
        </article>
      </div>
      <div class="alert blue"><AppIcon name="info" /><div>لا يمكنك تغيير دورك أو إيقاف حسابك، ولا يمكن إيقاف آخر مشرف عام أو تخفيض دوره. تخفيض الدور يسجّل خروج المشرف من كل الأجهزة، وكل تغيير يُسجَّل في سجل التدقيق.</div></div>
    </div>

    <Dialog v-model:visible="inviteOpen" modal header="دعوة مشرف" :style="{ width: '460px' }">
      <form id="invite-admin" class="flex flex-col gap-3" @submit.prevent="invite">
        <div class="flex flex-col gap-1.5"><label for="a-name" class="text-[13px] font-semibold">الاسم</label><InputText id="a-name" v-model="form.name" /></div>
        <div class="flex flex-col gap-1.5"><label for="a-email" class="text-[13px] font-semibold">البريد الإلكتروني</label><InputText id="a-email" v-model="form.email" type="email" dir="ltr" class="text-left" :invalid="!!form.email && !emailValid" /></div>
        <div class="flex flex-col gap-1.5">
          <label for="a-role" class="text-[13px] font-semibold">الدور</label>
          <Select v-model="form.role" input-id="a-role" :options="roleOptions" option-label="label" option-value="value" />
        </div>
      </form>
      <template #footer>
        <Button severity="secondary" text label="إلغاء" @click="inviteOpen = false" />
        <Button type="submit" form="invite-admin" label="إنشاء الدعوة" :loading="inviting" :disabled="form.name.trim().length < 3 || !emailValid" />
      </template>
    </Dialog>

    <InviteDeliveryDialog :delivery="delivery" :name="deliveryName" @close="delivery = null" />
  </div>
</template>
