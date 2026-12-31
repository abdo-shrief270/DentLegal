<script setup lang="ts">
import type { DcCondition, DcEditPolicy, DcLayout, DcSection, DcSectionType, DcTemplateKind } from '~/types/dc'

// One section of a template version: its settings and its Arabic (RTL) and English (LTR) text, side by side or one after
// the other as the version's layout says, with a live preview. Under it: the client-side checks (errors the server would
// refuse, and warnings) and whatever the server said about this section on the last save.
const section = defineModel<DcSection>({ required: true })
const props = defineProps<{ index: number; total: number; layout: DcLayout; readonly: boolean; preview: boolean; kind: DcTemplateKind; serverErrors?: string[]; serverWarnings?: string[] }>()
const emit = defineEmits<{ move: [delta: -1 | 1]; remove: [] }>()

const typeOptions = dcOptions(DC_SECTION_TYPE_LABELS)
const conditionOptions = dcOptions(DC_CONDITION_LABELS)
const policyOptions = dcOptions(DC_EDIT_POLICY_LABELS)
const issues = computed(() => (props.readonly ? [] : sectionChecks(section.value, props.kind)))
const errors = computed(() => [...issues.value.filter((i) => i.severity === 'error').map((i) => i.message), ...(props.serverErrors ?? [])])
const warnings = computed(() => [...issues.value.filter((i) => i.severity === 'warning').map((i) => i.message), ...(props.serverWarnings ?? [])])
const no = computed(() => props.index + 1)
const id = (field: string) => `dc-s${props.index}-${field}`

function set<K extends keyof DcSection>(key: K, value: DcSection[K]) {
  section.value = { ...section.value, [key]: value }
}
// A section of type LA or radiography belongs under its condition: picking the type sets it.
function setType(type: DcSectionType) {
  const condition: DcCondition = type === 'local_anaesthesia' ? 'local_anaesthesia' : type === 'radiography' ? 'radiography' : section.value.condition
  section.value = { ...section.value, sectionType: type, condition }
}
</script>

<template>
  <section class="card !p-0 overflow-hidden" :aria-label="`القسم ${no}`">
    <div class="flex flex-wrap items-center gap-2 border-b border-line px-4 py-2.5" style="background: var(--bg)">
      <span class="badge b-teal num">{{ no }}</span>
      <b class="text-[14px]">{{ DC_SECTION_TYPE_LABELS[section.sectionType] }}</b>
      <span class="badge" :class="section.condition === 'always' ? 'b-gray' : 'b-violet'">{{ DC_CONDITION_LABELS[section.condition] }}</span>
      <span class="badge b-blue">{{ DC_EDIT_POLICY_LABELS[section.editPolicy].label }}</span>
      <span v-if="section.mandatory" class="badge b-gold">إلزامي</span>
      <span v-if="section.reviewOnChange" class="badge b-amber">مراجعة عند التعديل</span>
      <span v-if="errors.length" class="badge b-red"><AppIcon name="alert" :size="13" /> {{ errors.length }} خطأ</span>
      <span v-if="warnings.length" class="badge b-amber"><AppIcon name="alert" :size="13" /> {{ warnings.length }} تنبيه</span>
      <span class="grow" />
      <template v-if="!readonly">
        <Button size="small" text rounded severity="secondary" :disabled="index === 0" :aria-label="`نقل القسم ${no} لأعلى`" @click="emit('move', -1)"><AppIcon name="chevD" :size="16" style="transform: rotate(180deg)" /></Button>
        <Button size="small" text rounded severity="secondary" :disabled="index === total - 1" :aria-label="`نقل القسم ${no} لأسفل`" @click="emit('move', 1)"><AppIcon name="chevD" :size="16" /></Button>
        <Button size="small" text rounded severity="danger" :aria-label="`حذف القسم ${no}`" @click="emit('remove')"><AppIcon name="trash" :size="16" /></Button>
      </template>
    </div>

    <div class="flex flex-col gap-3 p-4">
      <div v-if="!readonly" class="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
        <div class="field"><label :for="id('type')">نوع القسم</label>
          <Select :model-value="section.sectionType" :input-id="id('type')" :options="typeOptions" option-label="label" option-value="value" @update:model-value="setType" /></div>
        <div class="field"><label :for="id('cond')">الشرط</label>
          <Select :model-value="section.condition" :input-id="id('cond')" :options="conditionOptions" option-label="label" option-value="value" @update:model-value="(v: DcCondition) => set('condition', v)" /></div>
        <div class="field"><label :for="id('policy')">سياسة التعديل</label>
          <Select :model-value="section.editPolicy" :input-id="id('policy')" :options="policyOptions" option-label="label" option-value="value" @update:model-value="(v: DcEditPolicy) => set('editPolicy', v)" />
          <small class="muted">{{ DC_EDIT_POLICY_LABELS[section.editPolicy].hint }}</small></div>
        <div class="field"><label :for="id('dedupe')">مفتاح عدم التكرار (اختياري)</label>
          <InputText :id="id('dedupe')" :model-value="section.dedupeKey ?? ''" dir="ltr" class="mono" placeholder="—" @update:model-value="(v?: string) => set('dedupeKey', v || null)" />
          <small class="muted">قسمان بالمفتاح نفسه يُعرضان مرة واحدة في الإقرار المركّب.</small></div>
      </div>
      <div v-if="!readonly" class="flex flex-wrap gap-5 text-[13px]">
        <label class="flex items-center gap-2"><Checkbox :model-value="section.mandatory" binary :input-id="id('mand')" @update:model-value="(v: boolean) => set('mandatory', v)" /> إلزامي (لا يحذفه الطبيب)</label>
        <label class="flex items-center gap-2"><Checkbox :model-value="section.reviewOnChange" binary :input-id="id('review')" @update:model-value="(v: boolean) => set('reviewOnChange', v)" /> يُراجع عند تعديله</label>
      </div>
      <div v-else-if="section.dedupeKey" class="text-[12.5px] muted">مفتاح عدم التكرار: <span class="mono">{{ section.dedupeKey }}</span></div>

      <div class="grid gap-3" :class="layout === 'side_by_side' ? 'lg:grid-cols-2' : ''">
        <div class="lang-pane" dir="rtl">
          <div class="lang-h"><span>العربية</span><span class="faint">AR</span></div>
          <Textarea v-if="!readonly" :model-value="section.bodyAr" dir="rtl" lang="ar" auto-resize rows="4" class="w-full" :aria-label="`النص العربي — القسم ${no}`" @update:model-value="(v: string) => set('bodyAr', v)" />
          <div v-if="preview || readonly" class="preview-box"><DcBodyPreview :text="section.bodyAr" lang="ar" /></div>
        </div>
        <div class="lang-pane" dir="ltr">
          <div class="lang-h"><span>English</span><span class="faint">EN</span></div>
          <Textarea v-if="!readonly" :model-value="section.bodyEn" dir="ltr" lang="en" auto-resize rows="4" class="w-full" :aria-label="`النص الإنجليزي — القسم ${no}`" @update:model-value="(v: string) => set('bodyEn', v)" />
          <div v-if="preview || readonly" class="preview-box"><DcBodyPreview :text="section.bodyEn" lang="en" /></div>
        </div>
      </div>

      <ul v-if="errors.length" class="alert red m-0 flex-col !gap-1 list-none" role="status" :aria-label="`أخطاء القسم ${no}`">
        <li v-for="(m, i) in errors" :key="i" class="flex gap-2"><AppIcon name="x" :size="15" class="mt-1 shrink-0" /><span dir="auto">{{ m }}</span></li>
      </ul>
      <ul v-if="warnings.length" class="alert amber m-0 flex-col !gap-1 list-none" role="status" :aria-label="`تنبيهات القسم ${no}`">
        <li v-for="(m, i) in warnings" :key="i" class="flex gap-2"><AppIcon name="alert" :size="15" class="mt-1 shrink-0" /><span dir="auto">{{ m }}</span></li>
      </ul>
    </div>
  </section>
</template>

<style scoped>
.field { display: grid; gap: 6px; align-content: start; }
.field > label { font-size: 13px; font-weight: 600; }
.lang-pane { display: flex; flex-direction: column; gap: 6px; min-width: 0; }
.lang-h { display: flex; justify-content: space-between; font-size: 12.5px; font-weight: 700; color: var(--navy-900); }
.preview-box { border: 1px dashed var(--line-2); border-radius: 10px; padding: 10px 12px; background: #fcfdfd; }
.lang-pane[dir='ltr'] :deep(textarea) { font-family: "Segoe UI", system-ui, sans-serif; }
</style>
