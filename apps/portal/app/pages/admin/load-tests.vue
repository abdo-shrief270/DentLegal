<script setup lang="ts">
import type { JobStatus, LoadTestOverview, LoadTestParams, LoadTestRun } from '~/types/api'

definePageMeta({ layout: 'panel' })
useHead({ title: 'Load test — DentLegal' })

// Fires many consultations at once against the credits path (loadtest:consultations --scratch). It runs on a separate
// scratch database that is wiped first, with the AI service faked, so it never touches live data and costs nothing.
const api = useApi()
const toast = useToast()
const data = ref<LoadTestOverview | null>(null)
const loading = ref(true)
const starting = ref(false)
const params = reactive<LoadTestParams>({ dentists: 4, workers: 12, requests: 40, credits: 300 })
const expanded = ref<Record<string, boolean>>({})
const outputs = ref<Record<string, string | null>>({})

const active = computed(() => data.value?.runs.find((r) => r.status === 'queued' || r.status === 'running') ?? null)
const fields: { key: keyof LoadTestParams; label: string; hint: string }[] = [
  { key: 'dentists', label: 'الأطباء', hint: 'حسابات تجريبية تُنشأ في قاعدة الاختبار' },
  { key: 'workers', label: 'Workers', hint: 'عدد الطلبات المتزامنة في اللحظة نفسها' },
  { key: 'requests', label: 'الطلبات لكل worker', hint: 'استشارات يرسلها كل worker بالتتابع' },
  { key: 'credits', label: 'نقاط كل طبيب', hint: 'صغير عمدًا ليُختبر الرفض عند نفاد النقاط' },
]

async function load(quiet = false) {
  if (!quiet) loading.value = true
  try {
    data.value = await api.admin.loadTests()
    if (!quiet) Object.assign(params, data.value.defaults)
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

async function start() {
  starting.value = true
  try {
    const run = await api.admin.startLoadTest({ ...params })
    data.value?.runs.unshift(run)
    toast.add({ severity: 'success', summary: 'بدأ الـ load test', life: 3000 })
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    starting.value = false
  }
}

async function toggle(run: LoadTestRun) {
  expanded.value[run.id] = !expanded.value[run.id]
  if (expanded.value[run.id] && run.status === 'failed' && !(run.id in outputs.value)) {
    try { outputs.value[run.id] = (await api.admin.loadTest(run.id)).output ?? null } catch { outputs.value[run.id] = null }
  }
}
const total = computed(() => params.workers * params.requests)
const ms = (v: number | null) => (v === null ? '—' : `${Math.round(v)} ms`)
</script>

<template>
  <div>
    <PanelTopbar title="Load test" crumb="لوحة الإدارة / الجودة">
      <template #actions><MockDataBadge /></template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div class="alert teal">
        <AppIcon name="zap" :size="18" />
        <div>
          يعمل على قاعدة بيانات منفصلة (<bdi dir="ltr" class="font-semibold">{{ data?.database ?? '…' }}</bdi>) تُمسح قبل كل تشغيل، وخطوة AI فيه محاكاة:
          لا يلمس بيانات الأطباء الحقيقية ولا يكلّف شيئًا. يتحقق من أن النقاط لا تُخصم مرتين ولا تصبح سالبة تحت الضغط. يعمل على خادم الإنتاج نفسه، فاختر وقتًا هادئًا للاختبارات الكبيرة.
        </div>
      </div>

      <div class="card grid gap-4">
        <div class="grid gap-3 sm:grid-cols-2 xl:grid-cols-4">
          <label v-for="f in fields" :key="f.key" class="grid gap-1 text-[13px]">
            <span class="font-semibold">{{ f.label }}</span>
            <InputNumber v-model="params[f.key]" :min="data?.limits[f.key][0] ?? 1" :max="data?.limits[f.key][1] ?? 5000" locale="en-US" show-buttons fluid
              :input-id="`lt-${f.key}`" :disabled="!!active" />
            <small class="muted">{{ f.hint }}<template v-if="data"> · <bdi dir="ltr">{{ data.limits[f.key][0] }}–{{ data.limits[f.key][1] }}</bdi></template></small>
          </label>
        </div>
        <div class="flex flex-wrap items-center justify-between gap-3">
          <span class="text-[13px] muted">الإجمالي: {{ total }} طلب</span>
          <Button size="small" :loading="starting" :disabled="!data || !!active" data-testid="lt-start" @click="start"><AppIcon name="zap" :size="16" /> تشغيل الاختبار</Button>
        </div>
        <div v-if="active" class="grid gap-2" data-testid="lt-active">
          <span class="text-[13px]"><span class="badge" :class="JOB_STATUS[active.status].cls">{{ JOB_STATUS[active.status].label }}</span> يستغرق عادةً أقل من دقيقة…</span>
          <ProgressBar mode="indeterminate" style="height: 6px" />
        </div>
      </div>

      <div class="card !p-0 overflow-hidden">
        <h3 class="border-b border-line p-4 font-bold">التشغيلات</h3>
        <DataTable :value="data?.runs ?? []" :loading="loading" data-key="id" size="small" table-style="min-width: 46rem">
          <template #empty><div class="py-10 text-center muted">لا توجد تشغيلات بعد.</div></template>
          <Column header="التاريخ"><template #body="{ data: r }"><DualDate :value="r.createdAt" with-time /></template></Column>
          <Column header="الإعدادات"><template #body="{ data: r }"><span class="text-xs"><bdi dir="ltr">{{ r.params.workers }} × {{ r.params.requests }}</bdi> · {{ r.params.dentists }} أطباء</span></template></Column>
          <Column header="الحالة">
            <template #body="{ data: r }">
              <span v-if="r.status === 'succeeded'" class="badge" :class="r.passed ? 'b-green' : 'b-red'">{{ r.passed ? 'نجحت كل الفحوص' : 'فشل فحص' }}</span>
              <span v-else class="badge" :class="JOB_STATUS[r.status as JobStatus].cls">{{ JOB_STATUS[r.status as JobStatus].label }}</span>
            </template>
          </Column>
          <Column header="أُجيب / أُرسل" class="col-num"><template #body="{ data: r }"><span v-if="r.summary">{{ r.summary.answered }} / {{ r.summary.sent }}<small v-if="r.summary.exhausted" class="muted"> · رُفض لنفاد النقاط: {{ r.summary.exhausted }}</small><small v-if="r.summary.errors" class="text-red-700"> · أخطاء: {{ r.summary.errors }}</small></span></template></Column>
          <Column header="req/s" class="col-num"><template #body="{ data: r }"><bdi v-if="r.summary" dir="ltr">{{ r.summary.rps }}</bdi></template></Column>
          <Column header="p50 / p95 / p99" class="col-num"><template #body="{ data: r }"><bdi v-if="r.summary" dir="ltr" class="whitespace-nowrap text-xs">{{ ms(r.summary.p50Ms) }} / {{ ms(r.summary.p95Ms) }} / {{ ms(r.summary.p99Ms) }}</bdi></template></Column>
          <Column header-style="width: 7rem">
            <template #body="{ data: r }">
              <Button v-if="r.checks.length || r.error" text size="small" :label="expanded[r.id] ? 'إخفاء' : 'التفاصيل'" @click="toggle(r)" />
            </template>
          </Column>
          <template #footer>
            <template v-for="r in (data?.runs ?? []).filter((x) => expanded[x.id])" :key="r.id">
              <div class="grid gap-2 border-t border-line p-3 text-[13px]" :data-testid="`lt-detail-${r.id}`">
                <strong><DualDate :value="r.createdAt" with-time /></strong>
                <ul class="flex flex-wrap gap-1.5">
                  <li v-for="c in r.checks" :key="c.name" class="badge" :class="c.pass ? 'b-green' : 'b-red'"><bdi dir="ltr">{{ c.name }}</bdi> {{ c.pass ? '✓' : '✗' }}</li>
                </ul>
                <bdi v-if="r.error" dir="ltr" class="text-red-700">{{ r.error }}</bdi>
                <pre v-if="outputs[r.id]" dir="ltr" class="max-h-60 overflow-auto rounded-lg bg-slate-50 p-2 text-[11px]">{{ outputs[r.id] }}</pre>
              </div>
            </template>
          </template>
        </DataTable>
      </div>
    </div>
  </div>
</template>
