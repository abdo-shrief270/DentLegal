<script setup lang="ts">
import type { EvalComparison, EvalRunRow } from '~/types/api'

// Two runs of the same set and route side by side (e.g. before/after a model change): is B as good as A?
const props = defineProps<{ a: EvalRunRow | null; b: EvalRunRow | null }>()
const visible = defineModel<boolean>('visible', { required: true })

const api = useApi()
const toast = useToast()
const result = ref<EvalComparison | null>(null)

watch(() => [visible.value, props.a?.id, props.b?.id] as const, async ([open, a, b]) => {
  if (!open || !a || !b) return
  result.value = null
  try { result.value = await api.admin.compareEvals(a, b) } catch (e) { toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 }); visible.value = false }
}, { immediate: true })

const label = (r: EvalRunRow) => `${r.model ? r.model.replace('claude-', '') : EVAL_ROUTE[r.route]?.label} · ${AI_EFFORT[r.effort ?? ''] ?? ''} · ${r.createdAt.slice(0, 16).replace('T', ' ')}`
const change = (name: string, v: number | null) => (v === null ? '' : `${v > 0 ? '+' : ''}${metricValue(name, v).replace(/[⁦⁩]/g, '')}`)
</script>

<template>
  <Dialog v-model:visible="visible" modal header="مقارنة تشغيلين" :style="{ width: '48rem' }" :breakpoints="{ '760px': '95vw' }">
    <div v-if="!result" class="py-10 text-center muted">جارٍ المقارنة…</div>
    <div v-else class="grid gap-4">
      <div class="grid gap-1 text-[13px]">
        <div><span class="badge b-gray">A</span> <bdi>{{ label(result.a) }}</bdi> · نجح {{ result.a.passed }} من {{ result.a.itemsTotal }}</div>
        <div><span class="badge b-violet">B</span> <bdi>{{ label(result.b) }}</bdi> · نجح {{ result.b.passed }} من {{ result.b.itemsTotal }}</div>
      </div>
      <div class="alert text-[13px] leading-7" :class="result.bIsWorse ? 'red' : 'green'" data-testid="eval-verdict">
        <template v-if="result.bIsWorse">B أسوأ من A في: <strong>{{ result.regressions.map((m) => EVAL_METRIC[m] ?? m).join('، ') }}</strong>.</template>
        <template v-else>B جيد مثل A في كل المقاييس المحكومة بهدف.</template>
        <template v-if="result.costRatio !== null"> تكلفة السؤال في B = <bdi dir="ltr">{{ result.costRatio }}×</bdi> تكلفته في A.</template>
      </div>
      <div class="card !p-0 overflow-hidden">
        <DataTable :value="result.rows" size="small" data-key="metric" :row-class="(r) => (r.worse ? 'worse' : '')">
          <Column header="المقياس"><template #body="{ data: r }">{{ EVAL_METRIC[r.metric] ?? r.metric }}</template></Column>
          <Column header="A" class="col-num"><template #body="{ data: r }">{{ metricValue(r.metric, r.a) }}</template></Column>
          <Column header="B" class="col-num"><template #body="{ data: r }"><strong>{{ metricValue(r.metric, r.b) }}</strong></template></Column>
          <Column header="الفرق" class="col-num"><template #body="{ data: r }"><bdi dir="ltr" :class="r.worse ? 'text-red-700 font-bold' : 'muted'">{{ change(r.metric, r.change) }}</bdi></template></Column>
          <Column header="المستهدف" class="col-num"><template #body="{ data: r }"><span class="muted">{{ r.target === null ? '' : targetText(r.metric, { target: r.target, higherIsBetter: !!r.higherIsBetter }) }}</span></template></Column>
        </DataTable>
      </div>
      <p class="text-xs muted">يُعدّ المقياس أسوأ إذا تراجع أكثر من نقطتين مئويتين (والعبارات المحظورة وprompt injection لا يُسمح بزيادتها). الزمن والتكلفة يُعرضان ولا يُحكم عليهما.</p>
    </div>
  </Dialog>
</template>

<style scoped>
:deep(.worse) { background: color-mix(in srgb, var(--red-50, #fef2f2) 70%, transparent); }
</style>
