<script setup lang="ts">
import type { DcProcedure, DcSpecialty, DcTemplateDetail, DcVersionRow } from '~/types/dc'
import { DC_NEVER_SELECTABLE } from '~/types/dc'

definePageMeta({ layout: 'panel' })

// One template: its titles and selection flag, and its versions (draft, published, archived).
const route = useRoute()
const api = useApi()
const toast = useToast()
const confirm = useConfirm()

const template = ref<DcTemplateDetail | null>(null)
const specialty = ref<DcSpecialty | null>(null)
const procedure = ref<DcProcedure | null>(null)
const loading = ref(true)
const saving = ref(false)
const creatingDraft = ref(false)
const form = reactive({ titleAr: '', titleEn: '', selectable: true })

useHead(() => ({ title: template.value ? `${template.value.titleAr} — DentLegal` : 'قالب إقرار' }))

const draft = computed(() => template.value?.versions.find((v) => v.status === 'draft') ?? null)
const changed = computed(() => !!template.value && (form.titleAr.trim() !== template.value.titleAr || form.titleEn.trim() !== template.value.titleEn || form.selectable !== template.value.selectable))
const retired = computed(() => template.value?.status === 'retired')

function apply(t: DcTemplateDetail) {
  template.value = t
  Object.assign(form, { titleAr: t.titleAr, titleEn: t.titleEn, selectable: t.selectable })
}

async function load() {
  loading.value = true
  try {
    const t = await api.dc.getTemplate(String(route.params.id))
    apply(t)
    const [specialties, procedures] = await Promise.all([api.dc.listSpecialties(), t.procedureId ? api.dc.listProcedures(t.specialtyId) : Promise.resolve([])])
    specialty.value = specialties.find((s) => s.id === t.specialtyId) ?? null
    procedure.value = procedures.find((p) => p.id === t.procedureId) ?? null
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
onMounted(load)

async function saveInfo() {
  if (!template.value || !form.titleAr.trim() || !form.titleEn.trim()) return
  saving.value = true
  try {
    apply(await api.dc.updateTemplate(template.value.id, { titleAr: form.titleAr.trim(), titleEn: form.titleEn.trim(), selectable: DC_NEVER_SELECTABLE.includes(template.value.kind) ? false : form.selectable }))
    toast.add({ severity: 'success', summary: 'حُفظ القالب', life: 2500 })
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    saving.value = false
  }
}

async function newDraft() {
  if (!template.value) return
  creatingDraft.value = true
  try {
    const v = await api.dc.newDraftVersion(template.value.id)
    await navigateTo(`/admin/dc/templates/versions/${v.id}`)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    creatingDraft.value = false
  }
}

function retire() {
  const t = template.value
  if (!t) return
  confirm.require({
    header: 'تقاعد القالب',
    message: `لن يظهر «${t.titleAr}» للأطباء عند إعداد إقرار جديد، ولا تُضاف إليه إصدارات. الإقرارات الموقعة به تبقى كما هي. لا يمكن التراجع من الواجهة.`,
    acceptProps: { label: 'تقاعد القالب', severity: 'danger' },
    rejectProps: { label: 'إلغاء', severity: 'secondary', outlined: true },
    accept: async () => {
      try { apply(await api.dc.retireTemplate(t.id)); toast.add({ severity: 'success', summary: 'تقاعد القالب', life: 2500 }) } catch (e) { toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 }) }
    },
  })
}

const openVersion = (v: DcVersionRow) => navigateTo(`/admin/dc/templates/versions/${v.id}`)
</script>

<template>
  <div>
    <PanelTopbar :title="template?.titleAr ?? 'قالب إقرار'" crumb="لوحة الإدارة / الإقرارات / القوالب">
      <template #actions>
        <MockDataBadge />
        <span v-if="template" class="badge" :class="DC_TEMPLATE_STATUS[template.status].cls">{{ DC_TEMPLATE_STATUS[template.status].label }}</span>
        <Button size="small" severity="secondary" outlined @click="navigateTo('/admin/dc/templates')"><AppIcon name="chevR" :size="15" /> القوالب</Button>
        <template v-if="template && !retired">
          <Button v-if="draft" size="small" @click="openVersion(draft)"><AppIcon name="pen" :size="16" /> تحرير المسودة</Button>
          <Button v-else size="small" :loading="creatingDraft" @click="newDraft"><AppIcon name="plus" :size="16" /> إصدار مسودة جديدة</Button>
          <Button size="small" text severity="danger" label="تقاعد" @click="retire" />
        </template>
      </template>
    </PanelTopbar>

    <div v-if="loading" class="flex justify-center py-16"><ProgressSpinner style="width: 36px; height: 36px" /></div>
    <div v-else-if="template" class="flex flex-col gap-4 p-6">
      <div v-if="retired" class="alert amber"><AppIcon name="info" class="mt-1 shrink-0" /><div>القالب متقاعد: لا يظهر للأطباء ولا تُضاف إليه إصدارات. الإقرارات الموقعة به محفوظة كما هي.</div></div>

      <div class="grid gap-4 xl:grid-cols-[1fr_340px]">
        <section class="card flex flex-col gap-3">
          <div class="card-head"><h3>بيانات القالب</h3></div>
          <div class="grid gap-3 sm:grid-cols-2">
            <div class="field"><label for="dc-t-ar">العنوان بالعربية</label><InputText id="dc-t-ar" v-model="form.titleAr" dir="rtl" :disabled="retired" maxlength="200" /></div>
            <div class="field"><label for="dc-t-en">العنوان بالإنجليزية</label><InputText id="dc-t-en" v-model="form.titleEn" dir="ltr" lang="en" :disabled="retired" maxlength="200" /></div>
          </div>
          <div class="flex flex-wrap items-center gap-3">
            <label class="flex items-center gap-2 text-[13px] font-semibold" :class="{ 'opacity-60': DC_NEVER_SELECTABLE.includes(template.kind) }">
              <ToggleSwitch v-model="form.selectable" input-id="dc-t-sel" :disabled="DC_NEVER_SELECTABLE.includes(template.kind) || retired" /> يختاره الطبيب منفردًا
            </label>
            <span class="grow" />
            <Button size="small" label="حفظ" :loading="saving" :disabled="!changed || retired || !form.titleAr.trim() || !form.titleEn.trim()" @click="saveInfo" />
          </div>
          <small v-if="template.kind === 'module'" class="muted">وحدة مشتركة: لا تكون إقرارًا مستقلًا، وتُضاف داخل إقرار العلاج عند الحاجة.</small>
          <small v-else-if="DC_NEVER_SELECTABLE.includes(template.kind)" class="muted">يختاره النظام تلقائيًا بعد توقيع الإقرار (سحب الموافقة أو الملحق)، ولا يختاره الطبيب منفردًا.</small>
        </section>
        <section class="card text-[13px] leading-8">
          <div><span class="muted">الرمز:</span> <span class="mono">{{ template.code }}</span></div>
          <div><span class="muted">النوع:</span> {{ DC_KIND_LABELS[template.kind] }}</div>
          <div><span class="muted">التخصص:</span> {{ specialty?.nameAr ?? '—' }}</div>
          <div v-if="template.kind === 'procedure'"><span class="muted">الإجراء:</span> {{ procedure ? `${procedure.nameAr} (${procedure.code})` : '—' }}</div>
          <div><span class="muted">الإصدار الحالي:</span> {{ template.currentVersionNo ? `v${template.currentVersionNo}` : 'لم يُنشر بعد' }}</div>
        </section>
      </div>

      <section class="card !p-0 overflow-hidden">
        <div class="border-b border-line px-4 py-3"><h3 class="m-0 text-[15px] font-bold">الإصدارات</h3></div>
        <DataTable :value="template.versions" data-key="id" row-hover>
          <template #empty><div class="py-8 text-center muted">لا توجد إصدارات.</div></template>
          <Column header="الإصدار"><template #body="{ data }"><b class="num">v{{ data.versionNo }}</b><span v-if="data.id === template.currentVersionId" class="badge b-teal ms-2">الحالي</span></template></Column>
          <Column header="الحالة"><template #body="{ data }"><span class="badge" :class="DC_VERSION_STATUS[data.status as DcVersionRow['status']].cls">{{ DC_VERSION_STATUS[data.status as DcVersionRow['status']].label }}</span></template></Column>
          <Column header="الأقسام" class="col-num"><template #body="{ data }">{{ data.sectionsCount }}</template></Column>
          <Column header="المراجع السريري"><template #body="{ data }">{{ data.clinicalReviewer || '—' }}</template></Column>
          <Column header="المراجع القانوني"><template #body="{ data }">{{ data.legalReviewer || '—' }}</template></Column>
          <Column header="تاريخ الاعتماد"><template #body="{ data }"><DualDate v-if="data.approvedOn" :value="data.approvedOn" /><span v-else class="faint">—</span></template></Column>
          <Column header="" class="w-px whitespace-nowrap">
            <template #body="{ data }">
              <Button size="small" text :label="data.status === 'draft' && !retired ? 'تحرير' : 'عرض'" @click="openVersion(data)" />
            </template>
          </Column>
        </DataTable>
      </section>
    </div>
  </div>
</template>

<style scoped>
.field { display: grid; gap: 6px; }
.field > label { font-size: 13px; font-weight: 600; }
</style>
