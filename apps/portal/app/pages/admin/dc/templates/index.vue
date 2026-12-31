<script setup lang="ts">
import type { DcProcedure, DcSpecialty, DcTemplateInput, DcTemplateKind, DcTemplateRow, DcTemplateStatus } from '~/types/dc'
import { DC_NEVER_SELECTABLE } from '~/types/dc'
import { ApiError } from '~/types/client'

definePageMeta({ layout: 'panel' })
useHead({ title: 'قوالب الإقرارات — DentLegal' })

// The Dental Consent template library (DENTAL_CONSENT_PLAN.md §10): filter, create (with its draft version 1), retire.
const api = useApi()
const toast = useToast()
const confirm = useConfirm()

const templates = ref<DcTemplateRow[]>([])
const specialties = ref<DcSpecialty[]>([])
const procedures = ref<DcProcedure[]>([])
const loading = ref(true)
const filters = reactive({ kind: null as DcTemplateKind | null, specialtyId: null as string | null, status: 'active' as DcTemplateStatus | null, q: '' })

const kindOptions = [{ value: null, label: 'كل الأنواع' }, ...dcOptions(DC_KIND_LABELS)]
const statusOptions = [{ value: null, label: 'كل الحالات' }, ...dcOptions(DC_TEMPLATE_STATUS)]
const specialtyOptions = computed(() => [{ value: null, label: 'كل التخصصات' }, ...specialties.value.map((s) => ({ value: s.id, label: s.nameAr }))])
const specialtyName = (id: string | null) => (id ? specialties.value.find((s) => s.id === id)?.nameAr ?? '—' : '—')

async function load() {
  loading.value = true
  try {
    templates.value = await api.dc.listTemplates({ ...filters })
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
onMounted(async () => {
  try {
    ;[specialties.value, procedures.value] = await Promise.all([api.dc.listSpecialties(), api.dc.listProcedures()])
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  }
  await load()
})
let searchTimer: ReturnType<typeof setTimeout> | null = null
watch(() => [filters.kind, filters.specialtyId, filters.status], load)
watch(() => filters.q, () => { if (searchTimer) clearTimeout(searchTimer); searchTimer = setTimeout(load, 300) })

// ---------- create ----------
const createOpen = ref(false)
const creating = ref(false)
const attempted = ref(false)
const serverErrors = ref<Partial<Record<keyof DcTemplateInput, string>>>({})
const blank = (): DcTemplateInput => ({ code: '', kind: 'procedure', specialtyId: null, procedureId: null, titleAr: '', titleEn: '', selectable: true })
const form = reactive<DcTemplateInput>(blank())
const specialtyCode = computed(() => specialties.value.find((s) => s.id === form.specialtyId)?.code ?? null)
const errors = computed(() => ({ ...validateTemplateInput(form, specialtyCode.value), ...serverErrors.value }))
const shown = (field: keyof DcTemplateInput) => (attempted.value ? errors.value[field] : undefined)
const procedureOptions = computed(() => procedures.value.filter((p) => p.active && (!form.specialtyId || p.specialtyId === form.specialtyId)).map((p) => ({ value: p.id, label: `${p.nameAr} (${p.code})`, taken: !!p.templateId })))
// Radiology holds modules only.
const formSpecialtyOptions = computed(() => specialties.value.filter((s) => form.kind === 'module' || s.code !== DC_MODULES_ONLY_SPECIALTY).map((s) => ({ value: s.id, label: s.nameAr })))

function openCreate() {
  Object.assign(form, blank())
  attempted.value = false
  serverErrors.value = {}
  createOpen.value = true
}
watch(() => form.kind, (kind) => {
  if (DC_NEVER_SELECTABLE.includes(kind)) form.selectable = false
  if (kind !== 'procedure') form.procedureId = null
  if (form.specialtyId && !formSpecialtyOptions.value.some((o) => o.value === form.specialtyId)) form.specialtyId = null
})
watch(() => form.specialtyId, () => { if (form.procedureId && !procedureOptions.value.some((p) => p.value === form.procedureId)) form.procedureId = null })
// Picking a procedure fills the empty code and titles from the catalogue.
watch(() => form.procedureId, (id) => {
  const p = procedures.value.find((x) => x.id === id)
  if (!p) return
  form.specialtyId = p.specialtyId
  if (!form.code) form.code = p.code
  if (!form.titleAr) form.titleAr = p.nameAr
  if (!form.titleEn) form.titleEn = p.nameEn
})
watch(() => ({ ...form }), () => { serverErrors.value = {} })

async function create() {
  attempted.value = true
  if (Object.keys(errors.value).length) return
  creating.value = true
  try {
    const created = await api.dc.createTemplate(normalizeTemplateInput(form))
    createOpen.value = false
    toast.add({ severity: 'success', summary: 'أُنشئ القالب', detail: 'أُنشئت مسودة الإصدار 1. أضف أقسامها ثم انشرها.', life: 3500 })
    const draft = created.versions.find((v) => v.status === 'draft')
    await navigateTo(draft ? `/admin/dc/templates/versions/${draft.id}` : `/admin/dc/templates/${created.id}`)
  } catch (e) {
    const fields = e instanceof ApiError ? (e.details.fields as Record<string, string | string[]> | undefined) : undefined
    if (fields) serverErrors.value = Object.fromEntries(Object.entries(fields).map(([k, v]) => [k.replace(/_([a-z])/g, (_, c: string) => c.toUpperCase()), Array.isArray(v) ? v[0] : v]))
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    creating.value = false
  }
}

function retire(t: DcTemplateRow) {
  confirm.require({
    header: 'تقاعد القالب',
    message: `لن يظهر «${t.titleAr}» (${t.code}) للأطباء عند إعداد إقرار جديد، ولا تُضاف إليه إصدارات. الإقرارات الموقعة به تبقى كما هي. لا يمكن التراجع من الواجهة.`,
    acceptProps: { label: 'تقاعد القالب', severity: 'danger' },
    rejectProps: { label: 'إلغاء', severity: 'secondary', outlined: true },
    accept: async () => {
      try { await api.dc.retireTemplate(t.id); await load(); toast.add({ severity: 'success', summary: 'تقاعد القالب', life: 2500 }) } catch (e) { toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 }) }
    },
  })
}
</script>

<template>
  <div>
    <PanelTopbar title="قوالب الإقرارات" crumb="لوحة الإدارة / الإقرارات">
      <template #actions>
        <MockDataBadge />
        <Button size="small" severity="secondary" outlined @click="navigateTo('/admin/dc/import')"><AppIcon name="upload" :size="16" /> استيراد</Button>
        <Button size="small" @click="openCreate"><AppIcon name="plus" :size="16" /> قالب جديد</Button>
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div class="card !p-0 overflow-hidden">
        <div class="flex flex-wrap items-center gap-2 border-b border-line p-3">
          <Select v-model="filters.kind" :options="kindOptions" option-label="label" option-value="value" placeholder="كل الأنواع" aria-label="النوع" class="w-40" />
          <Select v-model="filters.specialtyId" :options="specialtyOptions" option-label="label" option-value="value" placeholder="كل التخصصات" aria-label="التخصص" filter class="w-52" />
          <Select v-model="filters.status" :options="statusOptions" option-label="label" option-value="value" placeholder="كل الحالات" aria-label="الحالة" class="w-36" />
          <span class="grow" />
          <IconField class="w-full sm:w-72">
            <InputIcon><AppIcon name="search" :size="16" /></InputIcon>
            <InputText v-model="filters.q" placeholder="بحث بالرمز أو العنوان" aria-label="بحث" class="w-full" />
          </IconField>
        </div>
        <DataTable :value="templates" :loading="loading" data-key="id" row-hover>
          <template #empty><div class="py-10 text-center muted">لا توجد قوالب مطابقة.</div></template>
          <Column header="الرمز"><template #body="{ data }"><span class="mono">{{ data.code }}</span></template></Column>
          <Column header="العنوان">
            <template #body="{ data }">
              <NuxtLink :to="`/admin/dc/templates/${data.id}`" class="link font-semibold">{{ data.titleAr }}</NuxtLink>
              <div class="text-xs muted" dir="ltr" lang="en" style="text-align: start">{{ data.titleEn }}</div>
            </template>
          </Column>
          <Column header="النوع"><template #body="{ data }"><span class="badge" :class="data.kind === 'module' ? 'b-violet' : data.kind === 'ga' ? 'b-red' : 'b-teal'">{{ DC_KIND_LABELS[data.kind as DcTemplateKind] }}</span></template></Column>
          <Column header="التخصص"><template #body="{ data }">{{ specialtyName(data.specialtyId) }}</template></Column>
          <Column header="الإصدار الحالي" class="col-num">
            <template #body="{ data }">
              <span v-if="data.currentVersionNo" class="badge b-green num">v{{ data.currentVersionNo }}</span>
              <span v-else class="faint">غير منشور</span>
              <span v-if="data.latestVersion?.status === 'draft'" class="badge b-amber ms-1">مسودة v{{ data.latestVersion.versionNo }}</span>
            </template>
          </Column>
          <Column header="يُختار منفردًا"><template #body="{ data }"><span :class="data.selectable ? '' : 'faint'">{{ data.selectable ? 'نعم' : 'لا' }}</span></template></Column>
          <Column header="الحالة"><template #body="{ data }"><span class="badge" :class="DC_TEMPLATE_STATUS[data.status as DcTemplateStatus].cls">{{ DC_TEMPLATE_STATUS[data.status as DcTemplateStatus].label }}</span></template></Column>
          <Column header="" class="w-px whitespace-nowrap">
            <template #body="{ data }">
              <div class="flex gap-1">
                <Button size="small" text label="فتح" @click="navigateTo(`/admin/dc/templates/${data.id}`)" />
                <Button v-if="data.status === 'active'" size="small" text severity="danger" label="تقاعد" @click="retire(data)" />
              </div>
            </template>
          </Column>
        </DataTable>
      </div>
      <div class="alert teal"><AppIcon name="info" class="mt-1 shrink-0" />
        <div>التخدير الموضعي والأشعة وحدات مشتركة لا تُختار منفردة: تُضاف إلى إقرار العلاج مرة واحدة عند الحاجة. التخدير العام إقرار مستقل يُربط بإقرار العلاج.</div>
      </div>
    </div>

    <Dialog v-model:visible="createOpen" modal header="قالب جديد" :style="{ width: '40rem' }" :breakpoints="{ '720px': '95vw' }">
      <form class="grid gap-3" novalidate @submit.prevent="create">
        <div class="grid gap-3 sm:grid-cols-2">
          <div class="field"><label for="dc-new-kind">النوع</label>
            <Select v-model="form.kind" input-id="dc-new-kind" :options="dcOptions(DC_KIND_LABELS)" option-label="label" option-value="value" :invalid="!!shown('kind')" />
            <small v-if="shown('kind')" class="danger">{{ shown('kind') }}</small></div>
          <div class="field"><label for="dc-new-code">الرمز</label>
            <InputText id="dc-new-code" v-model="form.code" dir="ltr" class="mono" placeholder="ENDO-RCT" :invalid="!!shown('code')" maxlength="80" />
            <small v-if="shown('code')" class="danger">{{ shown('code') }}</small></div>
        </div>
        <div class="grid gap-3 sm:grid-cols-2">
          <div class="field"><label for="dc-new-spec">التخصص{{ form.kind === 'procedure' ? '' : ' (اختياري)' }}</label>
            <Select v-model="form.specialtyId" input-id="dc-new-spec" :options="formSpecialtyOptions" option-label="label" option-value="value" placeholder="اختر التخصص" show-clear filter :invalid="!!shown('specialtyId')" />
            <small v-if="shown('specialtyId')" class="danger">{{ shown('specialtyId') }}</small></div>
          <div v-if="form.kind === 'procedure'" class="field"><label for="dc-new-proc">الإجراء</label>
            <Select v-model="form.procedureId" input-id="dc-new-proc" :options="procedureOptions" option-label="label" option-value="value" placeholder="اختر الإجراء" filter :invalid="!!shown('procedureId')">
              <template #option="{ option }"><span>{{ option.label }}</span><span v-if="option.taken" class="badge b-gray ms-2">له قالب</span></template>
            </Select>
            <small v-if="shown('procedureId')" class="danger">{{ shown('procedureId') }}</small></div>
        </div>
        <div class="field"><label for="dc-new-ar">العنوان بالعربية</label>
          <InputText id="dc-new-ar" v-model="form.titleAr" dir="rtl" maxlength="200" :invalid="!!shown('titleAr')" />
          <small v-if="shown('titleAr')" class="danger">{{ shown('titleAr') }}</small></div>
        <div class="field"><label for="dc-new-en">العنوان بالإنجليزية</label>
          <InputText id="dc-new-en" v-model="form.titleEn" dir="ltr" lang="en" maxlength="200" :invalid="!!shown('titleEn')" />
          <small v-if="shown('titleEn')" class="danger">{{ shown('titleEn') }}</small></div>
        <div class="flex flex-col gap-1.5">
          <label class="flex items-center gap-2 text-[13px] font-semibold" :class="{ 'opacity-60': DC_NEVER_SELECTABLE.includes(form.kind) }">
            <ToggleSwitch v-model="form.selectable" input-id="dc-new-sel" :disabled="DC_NEVER_SELECTABLE.includes(form.kind)" /> يختاره الطبيب منفردًا
          </label>
          <small v-if="form.kind === 'module'" class="muted">الوحدة المشتركة (مثل التخدير الموضعي أو الأشعة) لا تكون إقرارًا مستقلًا أبدًا: تُضاف تلقائيًا داخل إقرار العلاج عند الحاجة، لذا لا تُختار منفردة.</small>
        </div>
        <div class="alert blue text-[12.5px]"><AppIcon name="info" class="mt-1 shrink-0" />تُنشأ مسودة الإصدار 1 فارغة، وتفتح في المحرر لإضافة أقسامها.</div>
        <div class="flex justify-end gap-2 pt-1">
          <Button type="button" severity="secondary" outlined label="إلغاء" @click="createOpen = false" />
          <Button type="submit" label="إنشاء القالب" :loading="creating" />
        </div>
      </form>
    </Dialog>
  </div>
</template>

<style scoped>
.field { display: grid; gap: 6px; align-content: start; }
.field > label { font-size: 13px; font-weight: 600; }
</style>
