<script setup lang="ts">
import type { EvalEstimate, EvalOverview, EvalRoute, EvalRunRow } from '~/types/api'

// Starts an eval run. Routes that call Claude show an estimate and need the admin to approve a cost cap: the run
// never spends more than the cap (ai-svc stops before it), and the spend counts on «تكاليف AI».
// Several model/effort settings over the same questions run one after another (a batch), to compare them.
const MAX_CONFIGS = 6
const props = defineProps<{ overview: EvalOverview }>()
const emit = defineEmits<{ started: [runs: EvalRunRow[]] }>()
const visible = defineModel<boolean>('visible', { required: true })

interface Config { key: number; model: string; effort: string; cap: number | null; estimate: EvalEstimate | null }

const api = useApi()
const toast = useToast()
const form = reactive({ dataset: '', route: 'retrieve' as EvalRoute, limit: null as number | null, approved: false })
const configs = ref<Config[]>([])
const starting = ref(false)
let keys = 0

const set = computed(() => props.overview.sets.find((s) => s.name === form.dataset))
const paid = computed(() => EVAL_ROUTE[form.route]?.paid ?? false)
const items = computed(() => Math.min(set.value?.items ?? 0, form.limit ?? set.value?.items ?? 0))
const setOptions = computed(() => props.overview.sets.map((s) => ({ label: `${EVAL_SET[s.name] ?? s.name} · ${s.items} سؤالًا`, value: s.name })))
const routeOptions = computed(() => (set.value?.routes ?? []).map((r) => ({ label: EVAL_ROUTE[r]?.label ?? r, value: r })))
const modelOptions = computed(() => props.overview.models.map((m) => ({ label: m.label, value: m.id })))
const effortOptions = computed(() => props.overview.efforts.map((e) => ({ label: AI_EFFORT[e] ?? e, value: e })))
const sig = (c: Config) => `${c.model}|${c.effort}`
const duplicates = computed(() => new Set(configs.value.map(sig).filter((k, i, all) => all.indexOf(k) !== i)))
const totalEstimate = computed(() => configs.value.every((c) => c.estimate) ? configs.value.reduce((t, c) => t + c.estimate!.estimatedCostUsd, 0) : null)
const totalCap = computed(() => Math.round(configs.value.reduce((t, c) => t + (c.cap ?? 0), 0) * 100) / 100)
const capTooLow = (c: Config) => c.estimate !== null && (c.cap ?? 0) < c.estimate.estimatedCostUsd
const valid = computed(() => !!set.value && items.value > 0 && (!paid.value || (
  configs.value.length > 0 && configs.value.every((c) => !!c.model && !!c.effort && (c.cap ?? 0) > 0) && duplicates.value.size === 0 && form.approved)))
const spend = computed(() => props.overview.spend)

function fresh(): Config {
  const d = props.overview.defaults[form.route === 'case' ? 'case' : 'consult']
  return { key: ++keys, model: d.model, effort: d.effort, cap: null, estimate: null }
}
/** A new setting starts from the last one with the next effort up, so it differs from it. */
function add() {
  const last = configs.value[configs.value.length - 1]
  const c = fresh()
  if (last) {
    const efforts = props.overview.efforts
    const used = new Set(configs.value.map(sig))
    c.model = last.model
    c.effort = efforts.find((e) => !used.has(`${last.model}|${e}`)) ?? last.effort
  }
  configs.value.push(c)
}
function remove(key: number) { configs.value = configs.value.filter((c) => c.key !== key) }

watch(visible, (open) => {
  if (!open) return
  const first = props.overview.sets.find((s) => s.name === 'consult_v1') ?? props.overview.sets[0]
  Object.assign(form, { dataset: first?.name ?? '', route: first?.routes[0] ?? 'retrieve', limit: null, approved: false })
  configs.value = [fresh()]
}, { immediate: true })
watch(() => form.dataset, () => { if (set.value && !set.value.routes.includes(form.route)) form.route = set.value.routes[0]! })
watch(() => form.route, () => { configs.value = [fresh()] })

// Estimates are per model; refetch for each setting whose model or the question count changed.
const seen = new Map<number, string>()
watch([() => configs.value.map((c) => `${c.key}:${c.model}`).join(','), items, paid], () => {
  if (!paid.value || items.value < 1) return
  for (const c of configs.value) {
    const want = `${form.route}|${c.model}|${items.value}`
    if (seen.get(c.key) === want) continue
    seen.set(c.key, want)
    c.estimate = null
    api.admin.estimateEval(form.route as 'consult' | 'case', c.model, items.value).then((e) => {
      const now = configs.value.find((x) => x.key === c.key)
      if (!now || seen.get(c.key) !== want) return
      now.estimate = e
      now.cap = e.suggestedCapUsd
    }).catch((e) => toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 }))
  }
}, { immediate: true })
watch([totalCap, () => configs.value.map(sig).join(',')], () => { form.approved = false })

const basis = { last_eval: 'من آخر eval بهذا النموذج', live_use: 'من الاستخدام الفعلي آخر 30 يومًا', target: 'من الحد المستهدف (لم يُشغَّل هذا النموذج بعد)' }

async function start() {
  if (!valid.value) return
  starting.value = true
  try {
    const base = { dataset: form.dataset, limit: form.limit }
    let runs: EvalRunRow[]
    if (paid.value && configs.value.length > 1) {
      runs = await api.admin.startEvalBatch({
        ...base, route: form.route as 'consult' | 'case', configs: configs.value.map((c) => ({ model: c.model, effort: c.effort, maxCostUsd: c.cap ?? 0 })),
      })
    } else {
      const c = configs.value[0]!
      runs = [await api.admin.startEval({ ...base, route: form.route, ...(paid.value ? { model: c.model, effort: c.effort, maxCostUsd: c.cap ?? 0 } : {}) })]
    }
    visible.value = false
    emit('started', runs)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 5000 })
  } finally {
    starting.value = false
  }
}
</script>

<template>
  <Dialog v-model:visible="visible" modal header="تشغيل eval" :style="{ width: '44rem' }" :breakpoints="{ '640px': '95vw' }">
    <form class="grid gap-4" @submit.prevent="start">
      <label class="field"><span>مجموعة الأسئلة</span>
        <Select v-model="form.dataset" :options="setOptions" option-label="label" option-value="value" fluid aria-label="مجموعة الأسئلة" />
      </label>
      <div class="field">
        <span>ما الذي يُقاس</span>
        <SelectButton v-model="form.route" :options="routeOptions" option-label="label" option-value="value" :allow-empty="false" size="small" aria-label="المسار" />
        <small class="font-normal muted">{{ EVAL_ROUTE[form.route]?.hint }}</small>
      </div>
      <label class="field"><span>عدد الأسئلة (اختياري، الافتراضي: الكل)</span>
        <InputNumber v-model="form.limit" locale="en-US" :min="1" :max="set?.items ?? 500" :use-grouping="false" :placeholder="`الكل (${set?.items ?? 0})`" fluid aria-label="عدد الأسئلة"
          @input="(e) => { form.limit = typeof e.value === 'number' ? e.value : null }" />
      </label>

      <template v-if="paid">
        <div class="grid gap-2" data-testid="eval-configs">
          <div v-for="(c, i) in configs" :key="c.key" class="config" :class="{ dup: duplicates.has(sig(c)) }">
            <div class="grid gap-2 sm:grid-cols-[1fr_9rem_7rem_auto] items-end">
              <label class="field"><span>{{ configs.length > 1 ? `الإعداد ${i + 1}: النموذج` : 'النموذج' }}</span>
                <Select v-model="c.model" :options="modelOptions" option-label="label" option-value="value" fluid :aria-label="`النموذج ${i + 1}`" /></label>
              <label class="field"><span>Effort</span>
                <Select v-model="c.effort" :options="effortOptions" option-label="label" option-value="value" fluid :aria-label="`Effort ${i + 1}`" /></label>
              <label class="field"><span>السقف ($)</span>
                <InputNumber v-model="c.cap" locale="en-US" mode="decimal" :min="0.01" :max="200" :min-fraction-digits="2" :max-fraction-digits="2" fluid :aria-label="`سقف التكلفة ${i + 1}`"
                  @input="(e) => { c.cap = typeof e.value === 'number' ? e.value : null }" /></label>
              <Button v-if="configs.length > 1" type="button" text severity="secondary" size="small" aria-label="حذف الإعداد" @click="remove(c.key)"><AppIcon name="x" :size="16" /></Button>
            </div>
            <small class="muted">
              التقدير: <strong>{{ c.estimate ? usd(c.estimate.estimatedCostUsd) : '…' }}</strong>
              <template v-if="c.estimate"> ({{ usd(c.estimate.perItemUsd, 3) }} للسؤال، {{ basis[c.estimate.basis] }})</template>
            </small>
            <small v-if="duplicates.has(sig(c))" class="text-red-700">هذا الإعداد مكرر: غيّر النموذج أو الـ effort.</small>
            <small v-else-if="capTooLow(c)" class="text-red-700">السقف أقل من التقدير: قد يتوقف قبل أن يكمل كل الأسئلة.</small>
          </div>
          <div>
            <Button type="button" text size="small" :disabled="configs.length >= MAX_CONFIGS" data-testid="eval-add-config" @click="add">
              <AppIcon name="plus" :size="14" /> إضافة إعداد آخر للمقارنة
            </Button>
            <small v-if="configs.length > 1" class="muted">تعمل الإعدادات واحدًا بعد الآخر على الأسئلة نفسها، ثم قارنها معًا.</small>
          </div>
        </div>
        <div class="alert amber grid gap-2 text-[13px] leading-7" data-testid="eval-cost">
          <div>
            هذا الـ eval يستدعي Claude لكل سؤال، وتُحتسب تكلفته الفعلية.
            <template v-if="configs.length > 1">إجمالي التقدير: <strong>{{ totalEstimate === null ? '…' : usd(totalEstimate) }}</strong> لـ {{ configs.length }} إعدادات.</template>
            يتوقف كل تشغيل عند سقفه ولا يتجاوزه.
          </div>
          <div class="muted">صُرف اليوم {{ usd(spend.todayUsd) }} من الحد اليومي {{ usd(spend.dailyLimitUsd) }}.</div>
          <label class="flex items-start gap-2 font-semibold">
            <Checkbox v-model="form.approved" binary input-id="eval-approve" :disabled="totalEstimate === null" />
            <span>أوافق على صرف حتى {{ usd(totalCap) }} {{ configs.length > 1 ? 'على هذه التشغيلات معًا' : 'على هذا التشغيل' }}.</span>
          </label>
        </div>
      </template>
      <p v-else class="text-[13px] muted">هذا الـ eval لا يستدعي Claude ولا يكلّف شيئًا.</p>

      <p v-if="set && !set.verified" class="text-xs muted">الإجابات المتوقعة في هذه المجموعة مسودة لم يراجعها المحامي بعد.</p>
      <div class="flex justify-end gap-2">
        <Button type="button" severity="secondary" outlined label="إلغاء" @click="visible = false" />
        <Button type="submit" :label="!paid ? 'تشغيل' : configs.length > 1 ? `تشغيل ${configs.length} إعدادات والموافقة على التكلفة` : 'تشغيل والموافقة على التكلفة'" :loading="starting" :disabled="!valid" />
      </div>
    </form>
  </Dialog>
</template>

<style scoped>
.field { display: grid; gap: 6px; font-size: 13px; font-weight: 600; }
.config { display: grid; gap: 4px; padding: 10px; border: 1px solid var(--line, #e5e7eb); border-radius: 10px; }
.config.dup { border-color: #fca5a5; }
</style>
