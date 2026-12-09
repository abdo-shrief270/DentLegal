<script setup lang="ts">
import type { EvalEstimate, EvalOverview, EvalRoute, EvalRunRow } from '~/types/api'

// Starts an eval run. Routes that call Claude show an estimate and need the admin to approve a cost cap: the run
// never spends more than the cap (ai-svc stops before it), and the spend counts on «تكاليف الذكاء الاصطناعي».
const props = defineProps<{ overview: EvalOverview }>()
const emit = defineEmits<{ started: [run: EvalRunRow] }>()
const visible = defineModel<boolean>('visible', { required: true })

const api = useApi()
const toast = useToast()
const form = reactive({ dataset: '', route: 'retrieve' as EvalRoute, limit: null as number | null, model: '', effort: '', cap: null as number | null, approved: false })
const estimate = ref<EvalEstimate | null>(null)
const starting = ref(false)

const set = computed(() => props.overview.sets.find((s) => s.name === form.dataset))
const paid = computed(() => EVAL_ROUTE[form.route]?.paid ?? false)
const items = computed(() => Math.min(set.value?.items ?? 0, form.limit ?? set.value?.items ?? 0))
const setOptions = computed(() => props.overview.sets.map((s) => ({ label: `${EVAL_SET[s.name] ?? s.name} · ${s.items} عنصرًا`, value: s.name })))
const routeOptions = computed(() => (set.value?.routes ?? []).map((r) => ({ label: EVAL_ROUTE[r]?.label ?? r, value: r })))
const modelOptions = computed(() => props.overview.models.map((m) => ({ label: m.label, value: m.id })))
const effortOptions = computed(() => props.overview.efforts.map((e) => ({ label: AI_EFFORT[e] ?? e, value: e })))
const capTooLow = computed(() => paid.value && estimate.value !== null && (form.cap ?? 0) < estimate.value.estimatedCostUsd)
const valid = computed(() => !!set.value && items.value > 0 && (!paid.value || (!!form.model && !!form.effort && (form.cap ?? 0) > 0 && form.approved)))
const spend = computed(() => props.overview.spend)

watch(visible, (open) => {
  if (!open) return
  const first = props.overview.sets.find((s) => s.name === 'consult_v1') ?? props.overview.sets[0]
  Object.assign(form, { dataset: first?.name ?? '', route: first?.routes[0] ?? 'retrieve', limit: null, approved: false, cap: null })
}, { immediate: true })
watch(() => form.dataset, () => { if (set.value && !set.value.routes.includes(form.route)) form.route = set.value.routes[0]! })
watch(() => form.route, (r) => {
  const d = props.overview.defaults[r === 'case' ? 'case' : 'consult']
  Object.assign(form, { model: d.model, effort: d.effort, approved: false })
}, { immediate: true })

let seq = 0
watch([() => form.route, () => form.model, items], async () => {
  estimate.value = null
  if (!paid.value || !form.model || items.value < 1) return
  const mine = ++seq
  try {
    const e = await api.admin.estimateEval(form.route as 'consult' | 'case', form.model, items.value)
    if (mine !== seq) return
    estimate.value = e
    form.cap = e.suggestedCapUsd
    form.approved = false
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  }
}, { immediate: true })
watch(() => form.cap, () => { form.approved = false })

const basis = { last_eval: 'من آخر تقييم بهذا النموذج', live_use: 'من الاستخدام الفعلي لهذا النموذج آخر 30 يومًا', target: 'من الحد المستهدف في الخطة (لم يُشغَّل هذا النموذج بعد)' }

async function start() {
  if (!valid.value) return
  starting.value = true
  try {
    const run = await api.admin.startEval({
      dataset: form.dataset, route: form.route, limit: form.limit,
      ...(paid.value ? { model: form.model, effort: form.effort, maxCostUsd: form.cap ?? 0 } : {}),
    })
    visible.value = false
    emit('started', run)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 5000 })
  } finally {
    starting.value = false
  }
}
</script>

<template>
  <Dialog v-model:visible="visible" modal header="تشغيل تقييم" :style="{ width: '38rem' }" :breakpoints="{ '640px': '95vw' }">
    <form class="grid gap-4" @submit.prevent="start">
      <label class="field"><span>مجموعة الأسئلة</span>
        <Select v-model="form.dataset" :options="setOptions" option-label="label" option-value="value" fluid aria-label="مجموعة الأسئلة" />
      </label>
      <div class="field">
        <span>ما الذي يُقاس</span>
        <SelectButton v-model="form.route" :options="routeOptions" option-label="label" option-value="value" :allow-empty="false" size="small" aria-label="المسار" />
        <small class="font-normal muted">{{ EVAL_ROUTE[form.route]?.hint }}</small>
      </div>
      <label class="field"><span>عدد العناصر (اختياري: الكل)</span>
        <InputNumber v-model="form.limit" locale="en-US" :min="1" :max="set?.items ?? 500" :use-grouping="false" :placeholder="`الكل (${set?.items ?? 0})`" fluid aria-label="عدد العناصر"
          @input="(e) => { form.limit = typeof e.value === 'number' ? e.value : null }" />
      </label>

      <template v-if="paid">
        <div class="grid gap-3 sm:grid-cols-2">
          <label class="field"><span>النموذج</span><Select v-model="form.model" :options="modelOptions" option-label="label" option-value="value" fluid aria-label="النموذج" /></label>
          <label class="field"><span>الجهد</span><Select v-model="form.effort" :options="effortOptions" option-label="label" option-value="value" fluid aria-label="الجهد" /></label>
        </div>
        <div class="alert amber grid gap-2 text-[13px] leading-7" data-testid="eval-cost">
          <div>
            هذا التقييم يستدعي Claude لكل عنصر، وتُحتسب تكلفته الفعلية.
            التقدير: <strong>{{ estimate ? usd(estimate.estimatedCostUsd) : '…' }}</strong>
            <span v-if="estimate" class="muted">({{ usd(estimate.perItemUsd, 3) }} للعنصر، {{ basis[estimate.basis] }})</span>.
          </div>
          <label class="field !gap-1"><span>سقف التكلفة (دولار): لا يتجاوزه التقييم، ويتوقف عنده</span>
            <InputNumber v-model="form.cap" locale="en-US" mode="decimal" :min="0.01" :max="200" :min-fraction-digits="2" :max-fraction-digits="2" fluid aria-label="سقف التكلفة"
              @input="(e) => { form.cap = typeof e.value === 'number' ? e.value : null }" />
          </label>
          <small v-if="capTooLow" class="text-red-700">السقف أقل من التقدير: قد يتوقف التقييم قبل أن يكمل كل العناصر.</small>
          <div class="muted">صُرف اليوم {{ usd(spend.todayUsd) }} من الحد اليومي {{ usd(spend.dailyLimitUsd) }}.</div>
          <label class="flex items-start gap-2 font-semibold">
            <Checkbox v-model="form.approved" binary input-id="eval-approve" />
            <span>أوافق على صرف حتى {{ usd(form.cap ?? 0) }} على هذا التقييم.</span>
          </label>
        </div>
      </template>
      <p v-else class="text-[13px] muted">هذا التقييم لا يستدعي Claude ولا يكلّف شيئًا.</p>

      <p v-if="set && !set.verified" class="text-xs muted">الإجابات المتوقعة في هذه المجموعة مسودة لم يراجعها المحامي بعد.</p>
      <div class="flex justify-end gap-2">
        <Button type="button" severity="secondary" outlined label="إلغاء" @click="visible = false" />
        <Button type="submit" :label="paid ? 'تشغيل والموافقة على التكلفة' : 'تشغيل'" :loading="starting" :disabled="!valid" />
      </div>
    </form>
  </Dialog>
</template>

<style scoped>
.field { display: grid; gap: 6px; font-size: 13px; font-weight: 600; }
</style>
