<script setup lang="ts">
import type { EvalMultiComparison, EvalRunRow } from '~/types/api'

// 2–6 finished runs of the same set and route side by side (e.g. one model at several efforts, or several models).
// One run is the baseline; every other run is judged against it with the same rule as ai-svc's compare.
const props = defineProps<{ runs: EvalRunRow[] }>()
const visible = defineModel<boolean>('visible', { required: true })

const api = useApi()
const toast = useToast()
const result = ref<EvalMultiComparison | null>(null)
const baseId = ref<string | null>(null)

// Oldest first, so the default baseline is the run the others were made to beat.
const ordered = computed(() => [...props.runs].sort((x, y) => x.createdAt.localeCompare(y.createdAt) || (x.batchPosition ?? 0) - (y.batchPosition ?? 0)))
watch(visible, (open) => { if (open) baseId.value = ordered.value[0]?.id ?? null }, { immediate: true })

watch(() => [visible.value, baseId.value, ordered.value.map((r) => r.id).join(',')] as const, async ([open, base]) => {
  if (!open || !base || ordered.value.length < 2) return
  result.value = null
  const ids = [base, ...ordered.value.map((r) => r.id).filter((id) => id !== base)]
  try { result.value = await api.admin.compareManyEvals(ids) } catch (e) { toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 }); visible.value = false }
}, { immediate: true })

const name = (r: EvalRunRow) => (r.model ? `${r.model.replace('claude-', '')} · ${AI_EFFORT[r.effort ?? ''] ?? r.effort ?? ''}` : EVAL_ROUTE[r.route]?.label ?? r.route)
const baseOptions = computed(() => ordered.value.map((r) => ({ label: `${name(r)} · ${r.createdAt.slice(0, 16).replace('T', ' ')}`, value: r.id })))
/** Index of the best value in a row (ties: none highlighted), for metrics with a direction. */
function best(values: (number | null)[], higherIsBetter: boolean | null) {
  if (higherIsBetter === null) return -1
  const nums = values.filter((v): v is number => v !== null)
  if (nums.length < 2) return -1
  const top = higherIsBetter ? Math.max(...nums) : Math.min(...nums)
  return nums.filter((v) => v === top).length === 1 ? values.indexOf(top) : -1
}
const verdictFor = (id: string) => result.value?.verdicts.find((v) => v.id === id) ?? null
</script>

<template>
  <Dialog v-model:visible="visible" modal header="مقارنة التشغيلات" :style="{ width: '64rem' }" :breakpoints="{ '1060px': '96vw' }">
    <div class="grid gap-4">
      <label class="flex flex-wrap items-center gap-2 text-[13px] font-semibold">
        <span>الأساس الذي يُقارن به الباقي:</span>
        <Select v-model="baseId" :options="baseOptions" option-label="label" option-value="value" size="small" aria-label="الأساس" class="min-w-64" />
      </label>
      <div v-if="!result" class="py-10 text-center muted">جارٍ المقارنة…</div>
      <template v-else>
        <div class="grid gap-1 text-[13px]" data-testid="eval-verdicts">
          <div v-for="r in result.runs.slice(1)" :key="r.id" class="alert !py-1.5" :class="verdictFor(r.id)?.isWorse ? 'red' : 'green'">
            <span><bdi dir="ltr" class="font-bold">{{ name(r) }}</bdi>:
              <template v-if="verdictFor(r.id)?.isWorse"> أسوأ من الأساس في <strong>{{ verdictFor(r.id)!.regressions.map((m) => EVAL_METRIC[m] ?? m).join('، ') }}</strong>.</template>
              <template v-else> جيد مثل الأساس في كل المقاييس المحكومة بهدف.</template>
              <template v-if="verdictFor(r.id)?.costRatio != null"> تكلفة السؤال = <bdi dir="ltr">{{ verdictFor(r.id)!.costRatio }}×</bdi> الأساس.</template>
            </span>
          </div>
        </div>
        <div class="card !p-0 overflow-x-auto">
          <table class="cmp" data-testid="eval-compare-table">
            <thead>
              <tr>
                <th>المقياس</th>
                <th v-for="(r, i) in result.runs" :key="r.id" class="num">
                  <bdi dir="ltr">{{ name(r) }}</bdi>
                  <div class="text-[11px] font-normal muted">{{ i === 0 ? 'الأساس' : r.createdAt.slice(5, 16).replace('T', ' ') }}</div>
                </th>
                <th class="num">المستهدف</th>
              </tr>
            </thead>
            <tbody>
              <tr>
                <td>نجح</td>
                <td v-for="r in result.runs" :key="r.id" class="num">{{ r.passed }}/{{ r.itemsTotal }}</td>
                <td />
              </tr>
              <tr>
                <td>تكلفة التشغيل</td>
                <td v-for="r in result.runs" :key="r.id" class="num">{{ usd(r.costUsd) }}</td>
                <td />
              </tr>
              <tr v-for="m in result.metrics" :key="m.metric">
                <td>{{ EVAL_METRIC[m.metric] ?? m.metric }}</td>
                <td v-for="(v, i) in m.values" :key="i" class="num" :class="{ worse: m.worse[i], best: best(m.values, m.higherIsBetter) === i }">{{ metricValue(m.metric, v) }}</td>
                <td class="num muted">{{ m.target === null ? '' : targetText(m.metric, { target: m.target, higherIsBetter: !!m.higherIsBetter }) }}</td>
              </tr>
            </tbody>
          </table>
        </div>
        <p class="text-xs muted">
          الأحمر: أسوأ من الأساس بأكثر من نقطتين مئويتين (والعبارات المحظورة وprompt injection لا يُسمح بزيادتها). الأخضر: أفضل قيمة في الصف.
          الزمن والتكلفة يُعرضان ولا يُحكم عليهما.
        </p>
      </template>
    </div>
  </Dialog>
</template>

<style scoped>
.cmp { width: 100%; border-collapse: collapse; font-size: 13px; }
.cmp th, .cmp td { padding: 6px 10px; border-bottom: 1px solid var(--line, #e5e7eb); text-align: start; white-space: nowrap; }
.cmp th { background: var(--surface-2, #f8fafc); font-weight: 600; }
.cmp .num { text-align: center; font-variant-numeric: tabular-nums; }
.cmp td.worse { background: color-mix(in srgb, #fee2e2 80%, transparent); color: #b91c1c; font-weight: 700; }
.cmp td.best { background: color-mix(in srgb, #dcfce7 80%, transparent); font-weight: 700; }
</style>
