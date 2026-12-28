<script setup lang="ts">
import type { AddonPack } from '~/types/api'

definePageMeta({ layout: 'panel' })
useHead({ title: 'باقات النقاط — DentLegal' })

// Add-on packs admins grant from a dentist's page after payment outside the app. Packs are deactivated, never deleted.
const api = useApi()
const auth = useAuthStore()
const canManage = computed(() => auth.can('admin.credits.manage'))
const toast = useToast()
const packs = ref<AddonPack[]>([])
const loading = ref(true)
const dialogOpen = ref(false)
const saving = ref(false)
const editing = ref<AddonPack | null>(null)
const form = reactive({ name: '', credits: 500, priceSar: null as number | null, description: '' })

async function load() {
  loading.value = true
  try {
    packs.value = await api.admin.listAddonPacks()
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
onMounted(load)

function open(pack: AddonPack | null) {
  editing.value = pack
  Object.assign(form, pack
    ? { name: pack.name, credits: pack.credits, priceSar: pack.priceSar, description: pack.description ?? '' }
    : { name: '', credits: 500, priceSar: null, description: '' })
  dialogOpen.value = true
}

async function save() {
  saving.value = true
  const input = { name: form.name.trim(), credits: form.credits, priceSar: form.priceSar, description: form.description.trim() || null }
  try {
    if (editing.value) {
      const updated = await api.admin.updateAddonPack(editing.value.id, input)
      Object.assign(editing.value, updated)
    } else {
      packs.value.push(await api.admin.createAddonPack(input))
    }
    dialogOpen.value = false
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    saving.value = false
  }
}

async function toggle(pack: AddonPack) {
  try {
    Object.assign(pack, await api.admin.updateAddonPack(pack.id, { active: !pack.active }))
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  }
}
</script>

<template>
  <div>
    <PanelTopbar title="باقات النقاط" crumb="لوحة الإدارة">
      <template #actions>
        <MockDataBadge />
        <Button v-if="canManage" size="small" @click="open(null)"><AppIcon name="plus" :size="16" /> باقة جديدة</Button>
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div class="alert teal text-sm">
        النقطة = 0.01 دولار من تكلفة الذكاء الاصطناعي. لكل طبيب رصيد أساسي يُمنح مرة واحدة، والباقات تُضاف إليه بعد الدفع خارج التطبيق
        (من صفحة الطبيب: «إضافة رصيد») ولا تنتهي. السعر هنا للمرجعية فقط.
      </div>
      <div class="card !p-0 overflow-hidden">
        <DataTable :value="packs" :loading="loading" data-key="id" row-hover>
          <template #empty><div class="py-10 text-center muted">لا توجد باقات بعد.</div></template>
          <Column header="الباقة">
            <template #body="{ data }"><div class="font-semibold">{{ data.name }}</div><div v-if="data.description" class="text-xs muted">{{ data.description }}</div></template>
          </Column>
          <Column header="النقاط" class="col-num"><template #body="{ data }"><span class="num">{{ formatCredits(data.credits) }}</span></template></Column>
          <Column header="السعر المرجعي" class="col-num"><template #body="{ data }"><span v-if="data.priceSar !== null">{{ data.priceSar }} ر.س</span><span v-else class="faint">—</span></template></Column>
          <Column header="مرات المنح" class="col-num"><template #body="{ data }">{{ data.timesGranted ?? 0 }}</template></Column>
          <Column header="الحالة"><template #body="{ data }"><span class="badge" :class="data.active ? 'b-green' : 'b-gray'">{{ data.active ? 'مفعّلة' : 'موقوفة' }}</span></template></Column>
          <Column header="" class="w-px whitespace-nowrap">
            <template #body="{ data }">
              <div class="flex gap-1">
                <Button v-if="canManage" size="small" text label="تعديل" @click="open(data)" />
                <Button v-if="canManage" size="small" text :severity="data.active ? 'danger' : undefined" :label="data.active ? 'إيقاف' : 'تفعيل'" @click="toggle(data)" />
              </div>
            </template>
          </Column>
        </DataTable>
      </div>
    </div>

    <Dialog v-model:visible="dialogOpen" modal :header="editing ? 'تعديل الباقة' : 'باقة جديدة'" :style="{ width: '28rem' }" :breakpoints="{ '640px': '95vw' }">
      <form class="grid gap-3" @submit.prevent="save">
        <label class="field"><span>الاسم</span><InputText v-model="form.name" required minlength="2" maxlength="80" /></label>
        <div class="grid gap-3 sm:grid-cols-2">
          <label class="field"><span>النقاط</span><InputNumber locale="en-US" v-model="form.credits" :min="1" :max="10000000" /></label>
          <label class="field"><span>السعر المرجعي (ر.س)</span><InputNumber locale="en-US" v-model="form.priceSar" :min="0" :max-fraction-digits="2" /></label>
        </div>
        <label class="field"><span>وصف (اختياري)</span><InputText v-model="form.description" maxlength="240" /></label>
        <div class="flex justify-end gap-2 pt-2">
          <Button type="button" severity="secondary" outlined label="إلغاء" @click="dialogOpen = false" />
          <Button type="submit" label="حفظ" :loading="saving" :disabled="form.name.trim().length < 2 || !(form.credits > 0)" />
        </div>
      </form>
    </Dialog>
  </div>
</template>

<style scoped>
.field { display: grid; gap: 6px; font-size: 13px; font-weight: 600; }
</style>
