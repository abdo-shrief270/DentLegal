<script setup lang="ts">
import type { EvalOverview, EvalRunRow, JobStatus } from '~/types/api'

definePageMeta({ layout: 'panel' })
useHead({ title: 'التقييم الآلي — DentLegal' })

// Runs the eval sets (eval/datasets and the admins' «أسئلة التقييم») against ai-svc and keeps the results.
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

const active = computed(() => data.value?.runs.find((r) => r.status === 'queued' || r.status === 'running') ?? null)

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
watch(active, (run) => {
  if (run && !timer) timer = setInterval(() => load(true), 2000)
  if (!run && timer) { clearInterval(timer); timer = null }
})
onBeforeUnmount(() => { if (timer) clearInterval(timer) })

function started(run: EvalRunRow) {
  toast.add({ severity: 'success', summary: 'بدأ التقييم', life: 3000 })
  if (data.value) data.value.runs.unshift(run)
}
function open(run: EvalRunRow) {
  detailId.value = run.id
  detailOpen.value = true
}

const comparable = computed(() => {
  const [a, b] = selected.value
  return selected.value.length === 2 && a!.dataset === b!.dataset && a!.route === b!.route && a!.status === 'succeeded' && b!.status === 'succeeded'
})
// Older run is A, newer is B.
const pair = computed(() => [...selected.value].sort((x, y) => x.createdAt.localeCompare(y.createdAt)))
const progress = (r: EvalRunRow) => (r.itemsTotal ? Math.round((r.itemsDone / r.itemsTotal) * 100) : 0)
const headline = (r: EvalRunRow) => {
  const m = r.metrics ?? {}
  const key = ['citation_validity', 'recall@8', 'leak_rate', 'case_type_accuracy'].find((k) => k in m)
  return key ? `${EVAL_METRIC[key] ?? key}: ${metricValue(key, m[key])}` : ''
}
</script>

<template>
  <div>
    <PanelTopbar title="التقييم الآلي" crumb="لوحة الإدارة / الجودة">
      <template #actions>
        <MockDataBadge />
        <Button size="small" outlined severity="secondary" :disabled="!comparable" data-testid="eval-compare" @click="compareOpen = true">مقارنة</Button>
        <Button size="small" :disabled="!data || data.aiUnavailable || !!active" data-testid="eval-start" @click="startOpen = true"><AppIcon name="plus" :size="16" /> تشغيل تقييم</Button>
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div v-if="data?.aiUnavailable" class="alert amber"><AppIcon name="alert" :size="18" /> خدمة الذكاء الاصطناعي غير متاحة الآن، فلا يمكن بدء تقييم.</div>
      <div class="alert blue">
        <AppIcon name="chart" :size="18" />
        <div>الاسترجاع وحجب البيانات الشخصية مجانيان. الاستشارة وتحليل القضية يستدعيان Claude وتُحسب تكلفتهما في «تكاليف الذكاء الاصطناعي»، ولا يتجاوز التشغيل السقف الذي توافق عليه. اختر تشغيلين من نفس المجموعة والمسار ثم «مقارنة» لترى أثر تغيير النموذج.</div>
      </div>

      <div v-if="active" class="card grid gap-2" data-testid="eval-active">
        <div class="flex flex-wrap items-center gap-2 text-[13px]">
          <span class="badge" :class="JOB_STATUS[active.status].cls">{{ JOB_STATUS[active.status].label }}</span>
          <strong>{{ EVAL_SET[active.dataset] ?? active.dataset }}</strong> · {{ EVAL_ROUTE[active.route]?.label }}
          <span class="muted">{{ active.itemsDone }} من {{ active.itemsTotal }}</span>
          <span v-if="active.maxCostUsd" class="muted">· صُرف {{ usd(active.costUsd) }} من سقف {{ usd(active.maxCostUsd) }}</span>
        </div>
        <ProgressBar :value="progress(active)" :show-value="false" style="height: 8px" />
      </div>

      <div class="card !p-0 overflow-hidden">
        <DataTable v-model:selection="selected" :value="data?.runs ?? []" :loading="loading" data-key="id" size="small" row-hover table-style="min-width: 52rem"
          :row-class="() => 'cursor-pointer'" @row-click="(e) => open(e.data)">
          <template #empty><div class="py-10 text-center muted">لا توجد تشغيلات بعد. ابدأ بـ«تشغيل تقييم».</div></template>
          <Column selection-mode="multiple" header-style="width: 3rem" />
          <Column header="التاريخ"><template #body="{ data: r }"><DualDate :value="r.createdAt" with-time /></template></Column>
          <Column header="المجموعة"><template #body="{ data: r }">{{ EVAL_SET[r.dataset] ?? r.dataset }} <span v-if="!r.verified" class="badge b-amber">مسودة</span></template></Column>
          <Column header="المسار"><template #body="{ data: r }">{{ EVAL_ROUTE[r.route]?.label ?? r.route }}</template></Column>
          <Column header="النموذج"><template #body="{ data: r }"><bdi v-if="r.model" dir="ltr" class="text-xs">{{ r.model }}</bdi><span v-if="r.effort" class="muted text-xs"> · {{ AI_EFFORT[r.effort] ?? r.effort }}</span></template></Column>
          <Column header="الحالة"><template #body="{ data: r }"><span class="badge" :class="JOB_STATUS[r.status as JobStatus].cls">{{ JOB_STATUS[r.status as JobStatus].label }}</span></template></Column>
          <Column header="النتيجة">
            <template #body="{ data: r }">
              <span v-if="r.status === 'succeeded'">{{ r.passed }}/{{ r.itemsTotal }} <small class="muted">{{ headline(r) }}</small></span>
              <small v-else-if="r.error" class="text-red-700"><bdi dir="ltr">{{ r.error.slice(0, 60) }}</bdi></small>
            </template>
          </Column>
          <Column header="التكلفة"><template #body="{ data: r }"><span v-if="r.costUsd > 0 || r.maxCostUsd">{{ usd(r.costUsd) }}</span><span v-else class="muted">مجاني</span></template></Column>
        </DataTable>
      </div>
    </div>

    <EvalStartDialog v-if="data" v-model:visible="startOpen" :overview="data" @started="started" />
    <EvalRunDialog v-model:visible="detailOpen" :run-id="detailId" :targets="data?.targets ?? {}" />
    <EvalCompareDialog v-if="comparable" v-model:visible="compareOpen" :a="pair[0] ?? null" :b="pair[1] ?? null" />
  </div>
</template>
