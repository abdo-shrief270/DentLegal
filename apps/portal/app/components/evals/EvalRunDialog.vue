<script setup lang="ts">
import type { EvalRunDetail, EvalTarget } from '~/types/api'

// One run: its metrics beside the §5.14 targets, the items that did not pass, and the markdown report to download.
const props = defineProps<{ runId: string | null; targets: Record<string, EvalTarget> }>()
const visible = defineModel<boolean>('visible', { required: true })

const api = useApi()
const toast = useToast()
const run = ref<EvalRunDetail | null>(null)

watch(() => [visible.value, props.runId] as const, async ([open, id]) => {
  if (!open || !id) return
  run.value = null
  try { run.value = await api.admin.evalRun(id) } catch (e) { toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 }) }
}, { immediate: true })

const metrics = computed(() => Object.entries(run.value?.metrics ?? {}).map(([name, value]) => ({ name, value, ok: meets(props.targets[name], value) })))
const failures = computed(() => (run.value?.items ?? []).filter((i) => !i.ok))

function download() {
  if (!run.value?.report) return
  const url = URL.createObjectURL(new Blob([run.value.report], { type: 'text/markdown' }))
  const a = document.createElement('a')
  a.href = url
  a.download = `${run.value.createdAt.slice(0, 10)}-${run.value.dataset}-${run.value.route}.md`
  a.click()
  URL.revokeObjectURL(url)
}
</script>

<template>
  <Dialog v-model:visible="visible" modal header="نتيجة الـ eval" :style="{ width: '46rem' }" :breakpoints="{ '760px': '95vw' }">
    <div v-if="!run" class="py-10 text-center muted">جارٍ التحميل…</div>
    <div v-else class="grid gap-4">
      <div class="flex flex-wrap items-center gap-2 text-[13px]">
        <span class="badge" :class="EVAL_STATUS[run.status].cls">{{ EVAL_STATUS[run.status].label }}</span>
        <strong>{{ EVAL_SET[run.dataset] ?? run.dataset }}</strong> · {{ EVAL_ROUTE[run.route]?.label ?? run.route }}
        <span v-if="run.model" class="muted"><bdi dir="ltr">{{ run.model }}</bdi> · {{ AI_EFFORT[run.effort ?? ''] ?? run.effort }}</span>
        <span class="muted">· نجح {{ run.passed ?? 0 }} من {{ run.itemsTotal }}<template v-if="run.skipped"> · تُخطّي {{ run.skipped }} (بلغ سقف التكلفة)</template></span>
        <span v-if="run.costUsd > 0" class="muted">· التكلفة {{ usd(run.costUsd) }}<template v-if="run.maxCostUsd"> من سقف {{ usd(run.maxCostUsd) }}</template></span>
      </div>
      <div v-if="run.error" class="alert red text-[13px]"><bdi dir="ltr">{{ run.error }}</bdi></div>

      <div v-if="metrics.length" class="card !p-0 overflow-hidden">
        <DataTable :value="metrics" size="small" data-key="name">
          <Column header="المقياس"><template #body="{ data: m }">{{ EVAL_METRIC[m.name] ?? m.name }} <small class="muted" dir="ltr">{{ m.name }}</small></template></Column>
          <Column header="القيمة" class="col-num"><template #body="{ data: m }"><strong>{{ metricValue(m.name, m.value) }}</strong></template></Column>
          <Column header="المستهدف" class="col-num">
            <template #body="{ data: m }">
              <span v-if="m.ok !== null" class="badge" :class="m.ok ? 'b-green' : 'b-red'">{{ targetText(m.name, targets[m.name]) }} {{ m.ok ? '✓' : '✗' }}</span>
            </template>
          </Column>
        </DataTable>
      </div>

      <div v-if="failures.length">
        <h4 class="mb-2 font-bold">لم تنجح ({{ failures.length }})</h4>
        <ul class="grid max-h-64 gap-1.5 overflow-auto text-[13px]">
          <li v-for="f in failures" :key="f.id" class="flex gap-2"><bdi dir="ltr" class="font-semibold">{{ f.id }}</bdi><bdi class="muted">{{ f.detail }}</bdi></li>
        </ul>
      </div>
      <p v-if="!run.verified && run.status === 'succeeded'" class="text-xs muted">الإجابات المتوقعة مسودة لم يراجعها المحامي بعد، فاقرأ النتائج على هذا الأساس.</p>
      <div class="flex justify-end gap-2">
        <Button v-if="run.report" severity="secondary" outlined size="small" @click="download"><AppIcon name="download" :size="16" /> تنزيل التقرير</Button>
        <Button size="small" label="إغلاق" @click="visible = false" />
      </div>
    </div>
  </Dialog>
</template>
