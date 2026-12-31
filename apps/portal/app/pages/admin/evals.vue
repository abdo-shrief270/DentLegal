<script setup lang="ts">
import type { EvalOverview, EvalRunRow } from '~/types/api'

definePageMeta({ layout: 'panel' })
useHead({ title: 'Evals — DentLegal' })

// Runs the eval sets (tests/eval/datasets and the admins' «أسئلة الـ Evals») against ai-svc and keeps the results.
// Retrieval and PII are free; consult and case call Claude and need an approved cost cap.
const api = useApi()
const toast = useToast()
const data = ref<EvalOverview | null>(null)
const loading = ref(true)
const startOpen = ref(false)
const detailOpen = ref(false)
const detailId = ref<string | null>(null)
const compareOpen = ref(false)
const selected = ref<EvalRunRow[]>([])

const BUSY = ['waiting', 'queued', 'running']
const busy = computed(() => data.value?.runs.some((r) => BUSY.includes(r.status)) ?? false)
const active = computed(() => data.value?.runs.find((r) => r.status === 'queued' || r.status === 'running') ?? null)
// Runs of the active batch still waiting their turn.
const waiting = computed(() => {
  const runs = data.value?.runs ?? []
  const batch = active.value?.batchId ?? runs.find((r) => r.status === 'waiting')?.batchId
  return batch ? runs.filter((r) => r.batchId === batch && r.status === 'waiting') : []
})
const canceling = ref(false)

async function load(quiet = false) {
  if (!quiet) loading.value = true
  try {
    data.value = await api.admin.evals()
  } catch (e) {
    if (!quiet) toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
onMounted(load)

let timer: ReturnType<typeof setInterval> | null = null
watch(busy, (run) => {
  if (run && !timer) timer = setInterval(() => load(true), 2000)
  if (!run && timer) { clearInterval(timer); timer = null }
})
onBeforeUnmount(() => { if (timer) clearInterval(timer) })

function started(runs: EvalRunRow[]) {
  toast.add({ severity: 'success', summary: runs.length > 1 ? `بدأ تشغيل ${runs.length} إعدادات، واحدًا بعد الآخر` : 'بدأ تشغيل الـ eval', life: 3000 })
  if (data.value) data.value.runs.unshift(...[...runs].reverse())
}
async function cancelRest() {
  const batch = waiting.value[0]?.batchId
  if (!batch) return
  canceling.value = true
  try {
    const { canceled } = await api.admin.cancelEvalBatch(batch)
    toast.add({ severity: 'success', summary: `أُلغي ${canceled} من التشغيلات المنتظرة`, life: 3000 })
    await load(true)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    canceling.value = false
  }
}
function open(run: EvalRunRow) {
  detailId.value = run.id
  detailOpen.value = true
}

// 2–6 finished runs of the same set and route.
const comparable = computed(() => {
  const s = selected.value
  return s.length >= 2 && s.length <= 6 && s.every((r) => r.status === 'succeeded' && r.dataset === s[0]!.dataset && r.route === s[0]!.route)
})
const batchSize = (r: EvalRunRow) => data.value?.runs.filter((x) => x.batchId === r.batchId).length ?? 0
function selectBatch(r: EvalRunRow) {
  const runs = data.value?.runs ?? []
  selected.value = runs.filter((x) => x.batchId === r.batchId && x.status === 'succeeded')
}
const progress = (r: EvalRunRow) => (r.itemsTotal ? Math.round((r.itemsDone / r.itemsTotal) * 100) : 0)
const headline = (r: EvalRunRow) => {
  const m = r.metrics ?? {}
  const key = ['citation_validity', 'recall@8', 'leak_rate', 'case_type_accuracy'].find((k) => k in m)
  return key ? `${EVAL_METRIC[key] ?? key}: ${metricValue(key, m[key])}` : ''
}
</script>

<template>
  <div>
    <PanelTopbar title="Evals" crumb="لوحة الإدارة / الجودة">
      <template #actions>
        <MockDataBadge />
        <Button size="small" outlined severity="secondary" :disabled="!comparable" data-testid="eval-compare" @click="compareOpen = true">مقارنة{{ selected.length > 1 ? ` (${selected.length})` : '' }}</Button>
        <Button size="small" :disabled="!data || data.aiUnavailable || busy" data-testid="eval-start" @click="startOpen = true"><AppIcon name="plus" :size="16" /> تشغيل eval</Button>
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div v-if="data?.aiUnavailable" class="alert amber"><AppIcon name="alert" :size="18" /> خدمة AI غير متاحة الآن، فلا يمكن بدء eval.</div>
      <div class="alert blue">
        <AppIcon name="chart" :size="18" />
        <div>Retrieval وPII masking مجانيان. المستشار وتحليل القضايا يستدعيان Claude وتظهر تكلفتهما في «تكاليف AI»، ولا يتجاوز التشغيل سقف التكلفة الذي توافق عليه. لمقارنة النماذج أو مستويات الـ effort: أضف عدة إعدادات في «تشغيل eval» فتعمل واحدًا بعد الآخر، ثم اختر من 2 إلى 6 تشغيلات من المجموعة نفسها و«مقارنة».</div>
      </div>

      <div v-if="active" class="card grid gap-2" data-testid="eval-active">
        <div class="flex flex-wrap items-center gap-2 text-[13px]">
          <span class="badge" :class="EVAL_STATUS[active.status].cls">{{ EVAL_STATUS[active.status].label }}</span>
          <strong>{{ EVAL_SET[active.dataset] ?? active.dataset }}</strong> · {{ EVAL_ROUTE[active.route]?.label }}
          <span class="muted">{{ active.itemsDone }} من {{ active.itemsTotal }}</span>
          <span v-if="active.maxCostUsd" class="muted">· صُرف {{ usd(active.costUsd) }} من سقف {{ usd(active.maxCostUsd) }}</span>
          <bdi v-if="active.model" dir="ltr" class="text-xs muted">{{ active.model }}</bdi><span v-if="active.effort" class="text-xs muted">· {{ AI_EFFORT[active.effort] ?? active.effort }}</span>
          <span v-if="waiting.length" class="muted">· {{ waiting.length }} {{ waiting.length === 1 ? 'إعداد ينتظر' : 'إعدادات تنتظر' }} بعده</span>
          <Button v-if="waiting.length" size="small" text severity="danger" class="ms-auto" :loading="canceling" data-testid="eval-cancel-rest" @click="cancelRest">إلغاء المتبقي</Button>
        </div>
        <ProgressBar :value="progress(active)" :show-value="false" style="height: 8px" />
      </div>

      <div class="card !p-0 overflow-hidden">
        <DataTable v-model:selection="selected" :value="data?.runs ?? []" :loading="loading" data-key="id" size="small" row-hover table-style="min-width: 52rem"
          :row-class="() => 'cursor-pointer'" @row-click="(e) => open(e.data)">
          <template #empty><div class="py-10 text-center muted">لا توجد تشغيلات بعد. ابدأ بـ«تشغيل eval».</div></template>
          <Column selection-mode="multiple" header-style="width: 3rem" />
          <Column header="التاريخ"><template #body="{ data: r }"><DualDate :value="r.createdAt" with-time /></template></Column>
          <Column header="المجموعة"><template #body="{ data: r }">{{ EVAL_SET[r.dataset] ?? r.dataset }} <span v-if="!r.verified" class="badge b-amber">مسودة</span></template></Column>
          <Column header="ما يُقاس"><template #body="{ data: r }">{{ EVAL_ROUTE[r.route]?.label ?? r.route }}</template></Column>
          <Column header="النموذج"><template #body="{ data: r }"><bdi v-if="r.model" dir="ltr" class="text-xs">{{ r.model }}</bdi><span v-if="r.effort" class="muted text-xs"> · {{ AI_EFFORT[r.effort] ?? r.effort }}</span></template></Column>
          <Column header="الحالة">
            <template #body="{ data: r }">
              <span class="badge" :class="EVAL_STATUS[r.status as EvalRunRow['status']].cls">{{ EVAL_STATUS[r.status as EvalRunRow['status']].label }}</span>
              <button v-if="r.batchId" type="button" class="batch-link" title="اختيار تشغيلات هذه الدفعة المكتملة للمقارنة" @click.stop="selectBatch(r)">دفعة {{ r.batchPosition }}/{{ batchSize(r) }}</button>
            </template>
          </Column>
          <Column header="النتيجة">
            <template #body="{ data: r }">
              <span v-if="r.status === 'succeeded'">{{ r.passed }}/{{ r.itemsTotal }} <small class="muted">{{ headline(r) }}</small></span>
              <small v-else-if="r.error && r.status !== 'canceled'" class="text-red-700"><bdi dir="ltr">{{ r.error.slice(0, 60) }}</bdi></small>
            </template>
          </Column>
          <Column header="التكلفة" class="col-num"><template #body="{ data: r }"><span v-if="r.costUsd > 0 || r.maxCostUsd">{{ usd(r.costUsd) }}</span><span v-else class="muted">مجاني</span></template></Column>
        </DataTable>
      </div>
    </div>

    <EvalStartDialog v-if="data" v-model:visible="startOpen" :overview="data" @started="started" />
    <EvalRunDialog v-model:visible="detailOpen" :run-id="detailId" :targets="data?.targets ?? {}" />
    <EvalCompareAllDialog v-if="comparable" v-model:visible="compareOpen" :runs="selected" />
  </div>
</template>

<style scoped>
.batch-link { margin-inline-start: 6px; font-size: 11px; color: var(--p-primary-color, #4f46e5); text-decoration: underline dotted; }
</style>
