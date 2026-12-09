<script setup lang="ts">
import type { AiEffort, AiModelOption, AiSettings, AiUseSetting } from '~/types/api'

definePageMeta({ layout: 'panel' })
useHead({ title: 'نماذج الذكاء الاصطناعي — DentLegal' })

// The Claude model and effort for each use of AI. Saved per row; the next request uses it.
const api = useApi()
const toast = useToast()
const settings = ref<AiSettings | null>(null)
const loading = ref(true)
const draft = reactive<Record<string, { model: string; effort: AiEffort }>>({})
const saving = ref<string | null>(null)

async function load() {
  loading.value = true
  try {
    settings.value = await api.admin.aiSettings()
    for (const u of settings.value.uses) draft[u.use] = { model: u.model, effort: u.effort }
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
onMounted(load)

const modelById = computed(() => new Map((settings.value?.models ?? []).map((m) => [m.id, m])))
const modelOptions = computed(() => (settings.value?.models ?? []).map((m) => ({ value: m.id, label: m.label, price: priceText(m) })))
const effortOptions = computed(() => (settings.value?.efforts ?? []).map((e) => ({ value: e, label: `${AI_EFFORT[e] ?? e} (${e})` })))

function priceText(m: AiModelOption) {
  return `$${m.input} / $${m.output}`
}
function modelLabel(id: string) {
  return modelById.value.get(id)?.label ?? id
}
function dirty(u: AiUseSetting) {
  const d = draft[u.use]
  return !!d && (d.model !== u.model || d.effort !== u.effort)
}
function isDefault(u: AiUseSetting) {
  const d = draft[u.use]
  return !!d && d.model === u.defaultModel && d.effort === u.defaultEffort
}
/** Output price relative to the default model, to make the cost of a switch visible before saving. */
function costHint(u: AiUseSetting) {
  const d = draft[u.use]
  const chosen = d && modelById.value.get(d.model)
  const base = modelById.value.get(u.defaultModel)
  if (!chosen || !base || chosen.id === base.id) return null
  const ratio = chosen.output / base.output
  const times = (r: number) => `×${Number(r.toFixed(r < 10 ? 1 : 0))}`
  return ratio >= 1
    ? { dearer: true, text: 'أغلى من الافتراضي', times: times(ratio) }
    : { dearer: false, text: 'أرخص من الافتراضي', times: times(1 / ratio) }
}

async function save(u: AiUseSetting) {
  const d = draft[u.use]
  if (!d) return
  saving.value = u.use
  try {
    Object.assign(u, await api.admin.updateAiSetting(u.use, d))
    toast.add({ severity: 'success', summary: `تم حفظ إعداد «${AI_USE[u.use]?.label ?? u.use}». يُطبَّق من الطلب التالي.`, life: 3000 })
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    saving.value = null
  }
}

function resetDraft(u: AiUseSetting) {
  draft[u.use] = { model: u.defaultModel, effort: u.defaultEffort }
}
</script>

<template>
  <div>
    <PanelTopbar title="نماذج الذكاء الاصطناعي" crumb="لوحة الإدارة">
      <template #actions><MockDataBadge /></template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div class="alert teal text-sm leading-7">
        اختر نموذج Claude ومستوى الجهد لكل استخدام. يُطبَّق التغيير على الطلب التالي مباشرة.
        تُخصم النقاط بالتكلفة الفعلية، فالنموذج الأغلى أو الجهد الأعلى يستهلك نقاطًا أكثر ويستغرق وقتًا أطول.
        الجهد يتحكم في مقدار تفكير النموذج قبل الإجابة، وهو الجزء الأكبر من التكلفة في تحليل القضايا والمسودات.
        راقب الأثر في «سجل الذكاء الاصطناعي» (التكلفة ونسبة الاستشهادات الصحيحة) بعد كل تغيير.
      </div>

      <div v-if="loading" class="card py-10 text-center muted">جارٍ التحميل…</div>

      <div v-else-if="settings" class="grid gap-3">
        <div v-for="u in settings.uses" :key="u.use" class="card use-row">
          <div class="min-w-0">
            <div class="flex flex-wrap items-center gap-2">
              <h2 class="text-base font-bold">{{ AI_USE[u.use]?.label ?? u.use }}</h2>
              <span v-if="!u.customised" class="badge b-gray">الافتراضي</span>
              <span v-else class="badge b-blue">مخصّص</span>
            </div>
            <p class="text-xs muted mt-1">{{ AI_USE[u.use]?.hint }}</p>
            <p class="text-xs faint mt-1">
              الحالي: <bdi>{{ modelLabel(u.model) }}</bdi> · {{ AI_EFFORT[u.effort] ?? u.effort }}
              <template v-if="u.updatedAt"> · عُدّل {{ formatRelative(u.updatedAt) }}</template>
            </p>
          </div>

          <div v-if="draft[u.use]" class="controls">
            <label class="field">
              <span>النموذج</span>
              <Select v-model="draft[u.use]!.model" :options="modelOptions" option-label="label" option-value="value" :aria-label="`نموذج ${AI_USE[u.use]?.label ?? u.use}`">
                <template #option="{ option }">
                  <div class="flex w-full items-center justify-between gap-3"><span>{{ option.label }}</span><span class="mono text-xs muted" dir="ltr">{{ option.price }}</span></div>
                </template>
              </Select>
            </label>
            <label class="field">
              <span>مستوى الجهد</span>
              <Select v-model="draft[u.use]!.effort" :options="effortOptions" option-label="label" option-value="value" :aria-label="`جهد ${AI_USE[u.use]?.label ?? u.use}`" />
            </label>
            <div class="actions">
              <Button size="small" text label="الافتراضي" :disabled="isDefault(u)" @click="resetDraft(u)" />
              <Button size="small" label="حفظ" :disabled="!dirty(u)" :loading="saving === u.use" @click="save(u)" />
            </div>
            <p v-if="costHint(u)" class="hint text-xs" :class="costHint(u)!.dearer ? 'danger' : 'muted'">
              {{ costHint(u)!.text }} <bdi class="mono" dir="ltr">{{ costHint(u)!.times }}</bdi> (سعر الإخراج والتفكير)
            </p>
          </div>
        </div>

        <div class="card !p-0 overflow-hidden">
          <div class="px-4 pt-4 text-sm font-bold">أسعار النماذج (دولار لكل مليون رمز)</div>
          <DataTable :value="settings.models" data-key="id" class="mt-2">
            <Column header="النموذج" field="label" />
            <Column header="الإدخال"><template #body="{ data }"><span class="mono" dir="ltr">${{ data.input }}</span></template></Column>
            <Column header="الإدخال من الذاكرة المؤقتة"><template #body="{ data }"><span class="mono" dir="ltr">${{ data.cacheRead }}</span></template></Column>
            <Column header="الإخراج والتفكير"><template #body="{ data }"><span class="mono" dir="ltr">${{ data.output }}</span></template></Column>
          </DataTable>
          <p class="px-4 pb-4 pt-2 text-xs faint">Claude Haiku 5.5: الأسعار أعلى للطلبات التي تتجاوز 100 ألف رمز ($0.50 / $2.50).</p>
        </div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.use-row { display: grid; gap: 16px; grid-template-columns: minmax(0, 1fr); }
@media (min-width: 1024px) { .use-row { grid-template-columns: minmax(0, 1fr) minmax(0, 1.4fr); align-items: center; } }
.controls { display: grid; gap: 12px; grid-template-columns: minmax(0, 1fr); align-items: end; }
@media (min-width: 640px) { .controls { grid-template-columns: minmax(0, 1fr) minmax(0, 1fr) auto; } }
.actions { display: flex; flex-wrap: wrap; align-items: center; gap: 8px; justify-content: flex-end; }
.hint { grid-column: 1 / -1; margin: 0; }
.field { display: grid; gap: 6px; font-size: 13px; font-weight: 600; }
</style>
