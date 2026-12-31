<script setup lang="ts">
import type { AiCosts, CostGroup, InsightRange } from '~/types/api'

definePageMeta({ layout: 'panel' })
useHead({ title: 'تكاليف AI — DentLegal' })

// Claude spend by day, use, model and dentist (ai_runs), and the daily limit that triggers the admins' alert.
const api = useApi()
const auth = useAuthStore()
const canEditLimit = computed(() => auth.can('admin.ai_spend.manage'))
const toast = useToast()
const range = ref<InsightRange>('30d')
const data = ref<AiCosts | null>(null)
const loading = ref(true)
const limitInput = ref<number | null>(null)
const savingLimit = ref(false)

const ranges = [{ label: '7 أيام', value: '7d' }, { label: '30 يومًا', value: '30d' }, { label: '90 يومًا', value: '90d' }]
// Wrapped in LTR isolates so «$3.84» keeps its order inside Arabic sentences.
const usd = (v: number, digits = 2) => `\u2066$${v.toFixed(digits)}\u2069`
const thousands = (n: number) => n.toLocaleString('en-US')

async function load() {
  loading.value = true
  try {
    data.value = await api.admin.aiCosts(range.value)
    limitInput.value = data.value.spendLimit.dailyLimitUsd
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
watch(range, load, { immediate: true })

async function saveLimit() {
  if (!data.value || limitInput.value === null) return
  savingLimit.value = true
  try {
    data.value.spendLimit = await api.admin.setSpendLimit(limitInput.value)
    toast.add({ severity: 'success', summary: 'حُفظ الحد اليومي للتنبيه.', life: 3000 })
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    savingLimit.value = false
  }
}

const limit = computed(() => data.value?.spendLimit)
const usedPct = computed(() => Math.min(100, Math.round((limit.value?.usedShare ?? 0) * 100)))
const meterClass = computed(() => (usedPct.value >= 100 ? 'bg-[var(--red-600)]' : usedPct.value >= 80 ? 'bg-[var(--amber-600)]' : 'bg-[var(--teal-600)]'))

const chart = computed(() => {
  const d = data.value
  if (!d) return null
  return {
    labels: d.daily.map((x) => formatGregorian(x.day, true).replace(/ \d{4}$/, '')),
    datasets: [{ type: 'bar', label: 'التكلفة ($)', data: d.daily.map((x) => x.costUsd), backgroundColor: '#16a08a', borderRadius: 5, maxBarThickness: 16 }],
  }
})
const font = { family: 'Tajawal', size: 12 }
const chartOptions = computed(() => ({
  maintainAspectRatio: false,
  plugins: {
    legend: { display: false },
    tooltip: { rtl: true, callbacks: { label: (c: { raw: unknown }) => usd(Number(c.raw)) } },
    // The day's limit as a reference line would need a plugin; the meter beside the chart shows it instead.
  },
  scales: {
    x: { reverse: true, grid: { display: false }, ticks: { font, maxRotation: 0, autoSkip: true, maxTicksLimit: 10 } },
    y: { beginAtZero: true, position: 'right', ticks: { font, callback: (v: number | string) => `$${v}` } },
  },
}))

const share = (g: CostGroup) => (data.value && data.value.totalUsd > 0 ? g.costUsd / data.value.totalUsd : 0)
const useLabel = (k: string) => RUN_TYPE[k] ?? k
const modelLabel = (k: string) => ({ 'claude-opus-5-5': 'Claude Opus 5.5', 'claude-fable-5-2': 'Claude Fable 5.2', 'claude-sonnet-5-5': 'Claude Sonnet 5.5', 'claude-haiku-5-5': 'Claude Haiku 5.5' } as Record<string, string>)[k] ?? k

function exportCsv() {
  if (!data.value) return
  downloadCsv(`dentlegal-ai-costs-${range.value}.csv`, ['اليوم', 'التكلفة $'], data.value.daily.map((d) => [d.day, d.costUsd]))
}
</script>

<template>
  <div>
    <PanelTopbar title="تكاليف AI" crumb="لوحة الإدارة / الجودة">
      <template #actions>
        <MockDataBadge />
        <SelectButton v-model="range" :options="ranges" option-label="label" option-value="value" :allow-empty="false" size="small" aria-label="الفترة" />
        <Button size="small" severity="secondary" outlined :disabled="!data" @click="exportCsv"><AppIcon name="download" :size="16" /> تصدير CSV</Button>
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div v-if="data" class="grid gap-3.5 sm:grid-cols-2 xl:grid-cols-4">
        <KpiCard icon="zap" :value="usd(data.totalUsd)" label="إجمالي التكلفة" :detail="`${thousands(data.runs)} طلبًا إلى Claude`" />
        <KpiCard icon="calendar" :value="usd(data.avgPerDayUsd)" label="المتوسط اليومي" :detail="`اليوم حتى الآن ${usd(data.spendLimit.todayUsd)}`" />
        <KpiCard icon="activity" :value="data.runs ? usd(data.totalUsd / data.runs, 3) : '—'" label="متوسط تكلفة الطلب" :detail="`${thousands(data.tokens.output)} output tokens`" />
        <KpiCard icon="database" :value="data.cacheHitRate === null ? '—' : percent(data.cacheHitRate)" label="Cache hit rate" detail="قراءة الـ cache أرخص بنحو 10 مرات" />
      </div>

      <div class="grid gap-4 xl:grid-cols-3">
        <div class="card xl:col-span-2">
          <h3 class="mb-3 font-bold">التكلفة اليومية</h3>
          <div class="h-72"><Chart v-if="chart" type="bar" :data="chart" :options="chartOptions" class="h-full" /></div>
        </div>

        <div v-if="limit" class="card flex flex-col gap-3">
          <h3 class="font-bold">الحد اليومي للتنبيه</h3>
          <p class="text-[13px] leading-7 muted">
            يصل بريد للإدارة عند بلوغ 80% ثم 100% من الحد، مرة واحدة يوميًا لكل منهما. الحد للتنبيه فقط ولا يوقف الخدمة؛ طلبات الأطباء محدودة برصيد نقاطهم.
          </p>
          <div>
            <div class="mb-1 flex justify-between text-[13px]"><span>اليوم: <b>{{ usd(limit.todayUsd) }}</b></span><span class="muted">{{ usedPct }}% من {{ usd(limit.dailyLimitUsd) }}</span></div>
            <div class="h-2 overflow-hidden rounded-full" style="background: var(--line)" role="meter" :aria-valuenow="usedPct" aria-valuemin="0" aria-valuemax="100" aria-label="نسبة إنفاق اليوم من الحد">
              <div class="h-full rounded-full transition-all" :class="meterClass" :style="{ width: `${usedPct}%` }" />
            </div>
          </div>
          <div v-if="canEditLimit" class="flex items-end gap-2">
            <div class="flex flex-1 flex-col gap-1">
              <label for="limit" class="text-[13px] font-semibold">الحد اليومي (دولار)</label>
              <InputNumber locale="en-US" v-model="limitInput" input-id="limit" @input="(e) => (limitInput = typeof e.value === 'number' ? e.value : null)" :min="1" :max="10000" :min-fraction-digits="0" :max-fraction-digits="2" prefix="$" fluid />
            </div>
            <Button :loading="savingLimit" :disabled="limitInput === null || limitInput === limit.dailyLimitUsd" @click="saveLimit">حفظ</Button>
          </div>
          <p class="text-xs muted">
            <template v-if="limit.updatedBy">آخر تعديل: {{ limit.updatedBy }} · <DualDate :value="limit.updatedAt!" with-time inline /></template>
            <template v-else>الافتراضي {{ usd(limit.defaultLimitUsd) }} من إعدادات الخادم.</template>
            <span v-if="!limit.recipients" class="block text-[var(--amber-600)]">لا يوجد مستلمون للتنبيه: اضبط AI_HEALTH_RECIPIENTS على الخادم.</span>
          </p>
        </div>
      </div>

      <div v-if="data" class="grid gap-4 xl:grid-cols-3">
        <div v-for="block in [{ title: 'حسب الاستخدام', rows: data.byUse, label: useLabel }, { title: 'حسب النموذج', rows: data.byModel, label: modelLabel }]" :key="block.title" class="card !p-0 overflow-hidden">
          <h3 class="border-b border-line p-4 font-bold">{{ block.title }}</h3>
          <DataTable :value="block.rows" data-key="key" size="small">
            <template #empty><div class="py-6 text-center muted">لا توجد طلبات.</div></template>
            <Column header="البند"><template #body="{ data: g }"><bdi>{{ block.label(g.key) }}</bdi></template></Column>
            <Column header="التكلفة" class="col-num"><template #body="{ data: g }"><b>{{ usd(g.costUsd) }}</b> <span class="text-xs muted">{{ percent(share(g)) }}</span></template></Column>
            <Column header="الطلبات" class="col-num"><template #body="{ data: g }">{{ thousands(g.runs) }}</template></Column>
            <Column header="للطلب" class="col-num"><template #body="{ data: g }">{{ usd(g.avgCostUsd, 3) }}</template></Column>
          </DataTable>
        </div>
        <div class="card !p-0 overflow-hidden">
          <h3 class="border-b border-line p-4 font-bold">الأطباء الأعلى تكلفة</h3>
          <DataTable :value="data.topDentists" data-key="id" size="small">
            <template #empty><div class="py-6 text-center muted">لا توجد طلبات.</div></template>
            <Column header="الطبيب"><template #body="{ data: d }"><NuxtLink :to="`/admin/dentists/${d.id}`" class="link">{{ d.name }}</NuxtLink></template></Column>
            <Column header="التكلفة" class="col-num"><template #body="{ data: d }">{{ usd(d.costUsd) }}</template></Column>
            <Column header="الطلبات" class="col-num"><template #body="{ data: d }">{{ thousands(d.runs) }}</template></Column>
          </DataTable>
        </div>
      </div>

      <p v-if="data" class="text-xs leading-6 muted">
        الـ output tokens (ومنها تفكير النموذج) هي معظم تكلفة القضايا، ويقلّلها خفض الـ effort أو تغيير النموذج من «نماذج AI». الأسعار حسب النموذج الذي أجاب فعلًا.
      </p>
      <div v-if="loading && !data" class="py-10 text-center muted">جارٍ التحميل…</div>
    </div>
  </div>
</template>
