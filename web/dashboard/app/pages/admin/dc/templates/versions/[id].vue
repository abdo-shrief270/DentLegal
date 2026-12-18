<script setup lang="ts">
import type { DcLayout, DcSection, DcTemplateDetail, DcVersion } from '~/types/dc'

definePageMeta({ layout: 'panel' })

// Version editor (DENTAL_CONSENT_PLAN.md §6.1, §10): the ordered section list of a draft, saved as a whole (PUT).
// Published and archived versions open read-only.
const route = useRoute()
const api = useApi()
const toast = useToast()
const confirm = useConfirm()

const version = ref<DcVersion | null>(null)
const template = ref<DcTemplateDetail | null>(null)
const sections = ref<DcSection[]>([])
const layout = ref<DcLayout>('side_by_side')
const saved = ref('')
const loading = ref(true)
const saving = ref(false)
const creatingDraft = ref(false)
const preview = ref(true)
const publishOpen = ref(false)

const layoutOptions = dcOptions(DC_LAYOUT_LABELS)
const readonly = computed(() => version.value?.status !== 'draft')
const snapshot = () => JSON.stringify({ layout: layout.value, sections: sections.value })
const dirty = computed(() => !readonly.value && !!saved.value && snapshot() !== saved.value)
const sectionWarningCount = computed(() => sections.value.reduce((n, s) => n + sectionWarnings(s).length, 0))
const overall = computed(() => versionWarnings(sections.value))
const warningCount = computed(() => sectionWarningCount.value + overall.value.length)

useHead(() => ({ title: template.value && version.value ? `${template.value.titleAr} — الإصدار ${version.value.versionNo}` : 'محرر الإصدار' }))

function apply(v: DcVersion) {
  version.value = v
  layout.value = v.layout
  sections.value = v.sections.map((s) => ({ ...s }))
  saved.value = snapshot()
}

async function load() {
  loading.value = true
  try {
    const v = await api.dc.getVersion(String(route.params.id))
    template.value = await api.dc.getTemplate(v.templateId)
    apply(v)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
onMounted(load)
watch(() => route.params.id, load)

function addSection() {
  // A client-only id keeps the card stable while reordering; the PUT never sends ids.
  sections.value.push({ id: `new-${Date.now().toString(36)}-${sections.value.length}`, ordinal: sections.value.length + 1, sectionType: 'general', condition: 'always', dedupeKey: null, bodyAr: '', bodyEn: '', editPolicy: 'locked', mandatory: true, reviewOnChange: false })
  nextTick(() => document.getElementById(`dc-s${sections.value.length - 1}-type`)?.scrollIntoView({ behavior: 'smooth', block: 'center' }))
}

function move(index: number, delta: -1 | 1) {
  const list = sections.value
  const target = index + delta
  if (target < 0 || target >= list.length) return
  ;[list[index], list[target]] = [list[target]!, list[index]!]
}

function remove(index: number) {
  const s = sections.value[index]!
  if (!s.bodyAr.trim() && !s.bodyEn.trim()) { sections.value.splice(index, 1); return }
  confirm.require({
    header: 'حذف القسم',
    message: `سيُحذف القسم ${index + 1} («${DC_SECTION_TYPE_LABELS[s.sectionType]}») من المسودة. لا يُحفظ الحذف حتى تضغط «حفظ».`,
    acceptProps: { label: 'حذف', severity: 'danger' },
    rejectProps: { label: 'إلغاء', severity: 'secondary', outlined: true },
    accept: () => { sections.value.splice(index, 1) },
  })
}

async function save() {
  if (!version.value) return
  saving.value = true
  try {
    apply(await api.dc.saveSections(version.value.id, { layout: layout.value, sections: sections.value }))
    toast.add({ severity: 'success', summary: 'حُفظت المسودة', life: 2500 })
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    saving.value = false
  }
}

async function onPublished() {
  await load()
}

async function newDraft() {
  if (!template.value) return
  creatingDraft.value = true
  try {
    const draft = await api.dc.newDraftVersion(template.value.id)
    await navigateTo(`/admin/dc/templates/versions/${draft.id}`)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    creatingDraft.value = false
  }
}

const existingDraft = computed(() => template.value?.versions.find((v) => v.status === 'draft' && v.id !== version.value?.id) ?? null)

onBeforeRouteLeave(() => (dirty.value ? window.confirm('في المسودة تعديلات لم تُحفظ. مغادرة الصفحة دون حفظ؟') : true))
function beforeUnload(event: BeforeUnloadEvent) { if (dirty.value) event.preventDefault() }
onMounted(() => window.addEventListener('beforeunload', beforeUnload))
onBeforeUnmount(() => window.removeEventListener('beforeunload', beforeUnload))
</script>

<template>
  <div>
    <PanelTopbar :title="template ? `${template.titleAr} — الإصدار ${version?.versionNo ?? ''}` : 'محرر الإصدار'" crumb="لوحة الإدارة / الإقرارات / القوالب">
      <template #actions>
        <MockDataBadge />
        <span v-if="version" class="badge" :class="DC_VERSION_STATUS[version.status].cls">{{ DC_VERSION_STATUS[version.status].label }}</span>
        <Button v-if="template" size="small" severity="secondary" outlined @click="navigateTo(`/admin/dc/templates/${template.id}`)"><AppIcon name="chevR" :size="15" /> القالب</Button>
        <template v-if="version && !readonly">
          <Button size="small" severity="secondary" outlined label="حفظ" :loading="saving" :disabled="!dirty" @click="save" />
          <Button size="small" :disabled="dirty || !sections.length" @click="publishOpen = true"><AppIcon name="stamp" :size="16" /> نشر…</Button>
        </template>
      </template>
    </PanelTopbar>

    <div v-if="loading" class="flex justify-center py-16"><ProgressSpinner style="width: 36px; height: 36px" /></div>
    <div v-else-if="version && template" class="flex flex-col gap-4 p-6">
      <div class="card flex flex-wrap items-center gap-x-6 gap-y-2 text-[13px]">
        <span><span class="muted">الرمز:</span> <span class="mono">{{ template.code }}</span></span>
        <span><span class="muted">النوع:</span> {{ DC_KIND_LABELS[template.kind] }}</span>
        <span lang="en" dir="ltr" class="muted">{{ template.titleEn }}</span>
        <template v-if="version.status !== 'draft'">
          <span><span class="muted">المراجع السريري:</span> {{ version.clinicalReviewer || '—' }}</span>
          <span><span class="muted">المراجع القانوني:</span> {{ version.legalReviewer || '—' }}</span>
          <span v-if="version.approvedOn"><span class="muted">تاريخ الاعتماد:</span> <DualDate :value="version.approvedOn" inline /></span>
        </template>
        <span class="grow" />
        <label class="flex items-center gap-2"><ToggleSwitch v-model="preview" input-id="dc-preview" /> <span>المعاينة الحية</span></label>
      </div>

      <div v-if="readonly" class="alert blue" role="note"><AppIcon name="lock" class="mt-1 shrink-0" />
        <div class="grow">هذا الإصدار {{ DC_VERSION_STATUS[version.status].label }} ولا يُعدّل. أي تغيير يكون في مسودة جديدة تُنسخ من آخر إصدار.</div>
        <Button v-if="existingDraft" size="small" outlined label="فتح المسودة الحالية" @click="navigateTo(`/admin/dc/templates/versions/${existingDraft.id}`)" />
        <Button v-else-if="template.status === 'active'" size="small" label="إصدار مسودة جديدة" :loading="creatingDraft" @click="newDraft" />
      </div>

      <div v-else class="card flex flex-col gap-3">
        <div class="flex flex-wrap items-center gap-3">
          <span class="text-[13px] font-semibold">عرض اللغتين</span>
          <SelectButton v-model="layout" :options="layoutOptions" option-label="label" option-value="value" :allow-empty="false" size="small" />
          <span class="grow" />
          <span v-if="dirty" class="badge b-amber">تعديلات غير محفوظة</span>
          <span class="badge" :class="warningCount ? 'b-amber' : 'b-green'">{{ warningCount ? `${warningCount} تنبيه` : 'لا تنبيهات' }}</span>
        </div>
        <details class="text-[12.5px] muted">
          <summary class="cursor-pointer font-semibold">صيغة النص</summary>
          <div class="mt-2 leading-7">
            فقرات يفصلها سطر فارغ · <span class="mono">- </span> في أول السطر لبند في قائمة · <span class="mono">**نص**</span> للخط العريض ·
            <span v-pre class="mono">{{tooth}}</span> رقم السن و<span v-pre class="mono">{{area}}</span> المنطقة، يكتبهما الطبيب عند إعداد الإقرار.
            لا نسب مئوية ولا معدلات رقمية للمخاطر. نص التخدير الموضعي والأشعة يكون في أقسام بشرطها.
          </div>
        </details>
        <ul v-if="overall.length" class="alert amber m-0 list-none flex-col !gap-1">
          <li v-for="w in overall" :key="w.code" class="flex gap-2"><AppIcon name="alert" :size="15" class="mt-1 shrink-0" />{{ w.message }}</li>
        </ul>
      </div>

      <DcSectionCard
        v-for="(section, i) in sections" :key="section.id ?? i"
        v-model="sections[i]!" :index="i" :total="sections.length" :layout="readonly ? version.layout : layout" :readonly="readonly" :preview="preview"
        @move="(d) => move(i, d)" @remove="remove(i)"
      />
      <div v-if="!sections.length" class="card py-10 text-center muted">لا توجد أقسام بعد.{{ readonly ? '' : ' أضف أول قسم.' }}</div>

      <div v-if="!readonly" class="flex flex-wrap items-center gap-2">
        <Button outlined @click="addSection"><AppIcon name="plus" :size="16" /> إضافة قسم</Button>
        <span class="grow" />
        <Button label="حفظ المسودة" :loading="saving" :disabled="!dirty" @click="save" />
      </div>
    </div>

    <DcPublishDialog v-if="version && template" v-model:visible="publishOpen" :version="version" :template-title="template.titleAr" :warning-count="warningCount" @published="onPublished" />
  </div>
</template>
