<script setup lang="ts">
import type { HealthComponent, HealthSnapshot, SecurityEventRow, SecuritySeverity, SecuritySummary } from '~/types/security'

definePageMeta({ layout: 'panel' })
useHead({ title: 'الأمان والمراقبة — DentLegal' })

// «الأمان والمراقبة» (backend Security module, docs/runbook.md): security events recorded by the server (repeated
// failures, lock-outs, new devices, admin and content changes, AI usage spikes), their counts, and the deep health
// check run on the server. Read-only.
const api = useApi()
const toast = useToast()

const summary = ref<SecuritySummary | null>(null)
const health = ref<HealthSnapshot | null>(null)
const healthLoading = ref(false)
const events = ref<SecurityEventRow[]>([])
const total = ref(0)
const page = ref(1)
const loading = ref(true)

const type = ref<string | null>(null)
const severity = ref<SecuritySeverity | null>(null)
const from = ref('')
const to = ref('')

const notify = (e: unknown) => toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })

async function loadEvents() {
  loading.value = true
  try {
    const res = await api.security.events({ type: type.value, severity: severity.value, from: from.value || null, to: to.value || null, page: page.value })
    events.value = res.events
    total.value = res.total
  } catch (e) {
    notify(e)
  } finally {
    loading.value = false
  }
}

async function loadSummary() {
  try {
    summary.value = await api.security.summary()
  } catch (e) {
    notify(e)
  }
}

async function loadHealth() {
  healthLoading.value = true
  try {
    health.value = await api.security.health()
  } catch (e) {
    notify(e)
  } finally {
    healthLoading.value = false
  }
}

onMounted(() => Promise.all([loadSummary(), loadEvents(), loadHealth()]))
watch([type, severity, from, to], () => {
  page.value = 1
  loadEvents()
})

function onPage(e: { page: number }) {
  page.value = e.page + 1
  loadEvents()
}

function refresh() {
  return Promise.all([loadSummary(), loadEvents(), loadHealth()])
}

function clearFilters() {
  type.value = null
  severity.value = null
  from.value = ''
  to.value = ''
}

/** Clicking a count in «آخر 7 أيام حسب النوع» filters the list by that type. */
function filterType(value: string) {
  type.value = value
  document.getElementById('security-events')?.scrollIntoView({ behavior: 'smooth' })
}

const typeOptions = computed(() => [
  { label: 'كل الأنواع', value: null },
  ...(summary.value?.types ?? Object.keys(EVENT_LABELS).map((value) => ({ value, label: eventLabel(value) }))).map((t) => ({ label: t.label, value: t.value })),
])
const severityOptions = [
  { label: 'الكل', value: null },
  { label: SEVERITY.high.label, value: 'high' },
  { label: SEVERITY.medium.label, value: 'medium' },
  { label: SEVERITY.low.label, value: 'low' },
]
const typeCounts = computed(() => Object.entries(summary.value?.byType7d ?? {}).sort((a, b) => b[1] - a[1]))
const healthRows = computed(() => (Object.keys(HEALTH_LABELS) as HealthComponent[]).map((c) => ({ id: c, label: HEALTH_LABELS[c], state: health.value?.checks[c] ?? null })))
const filtered = computed(() => !!(type.value || severity.value || from.value || to.value))
</script>

<template>
  <div>
    <PanelTopbar title="الأمان والمراقبة" crumb="لوحة الإدارة / الأمان">
      <template #actions>
        <MockDataBadge />
        <Button size="small" severity="secondary" outlined :loading="loading || healthLoading" @click="refresh"><AppIcon name="refresh" :size="15" /> تحديث</Button>
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div class="alert blue">
        <AppIcon name="info" class="mt-1 shrink-0" />
        <div>
          يسجّل الخادم هنا الأحداث الأمنية: محاولات الدخول الخاطئة المتكررة والإيقاف المؤقت للحسابات، رموز التحقق الخاطئة، الدخول إلى البوابة من جهاز جديد،
          تغييرات حسابات الإدارة والإعدادات، والاستخدام غير المعتاد للذكاء الاصطناعي. الأحداث عالية الخطورة تُرسل فورًا إلى قناة التنبيهات،
          ويصل ملخص يومي بالبريد إلى المديرين. السجل لا يُعدَّل ولا يُحذف.
        </div>
      </div>

      <div class="grid gap-3.5 sm:grid-cols-2 xl:grid-cols-4">
        <KpiCard icon="shield" :value="summary?.last24h.total ?? '—'" label="أحداث آخر 24 ساعة" :detail="summary ? `${summary.last24h.high} عالية · ${summary.last24h.medium} متوسطة` : undefined" />
        <KpiCard icon="alert" :value="summary?.last24h.high ?? '—'" label="عالية الخطورة (24 ساعة)" detail="تُرسل إلى قناة التنبيهات فور حدوثها" />
        <KpiCard icon="history" :value="summary?.last7d.total ?? '—'" label="أحداث آخر 7 أيام" :detail="summary ? `${summary.last7d.high} عالية · ${summary.last7d.medium} متوسطة · ${summary.last7d.low} منخفضة` : undefined" />
        <KpiCard icon="activity" :value="health ? (health.status === 'ok' ? 'سليم' : 'خلل') : '—'" label="فحص صحة النظام" :detail="health ? `آخر فحص ${formatRiyadh(health.checkedAt)}` : undefined" />
      </div>

      <div class="grid gap-4 xl:grid-cols-[minmax(0,1fr)_minmax(0,1fr)]">
        <section class="card" aria-label="حالة النظام">
          <div class="card-head">
            <h3>حالة النظام الآن</h3>
            <span v-if="health" class="badge" :class="health.status === 'ok' ? 'b-green' : 'b-red'">{{ health.status === 'ok' ? 'كل المكونات تعمل' : 'يوجد مكوّن متعطل' }}</span>
          </div>
          <ul class="grid gap-2" data-test="health-list">
            <li v-for="row in healthRows" :key="row.id" class="flex items-center justify-between gap-3 text-[13.5px]">
              <span>{{ row.label }}</span>
              <span v-if="row.state === 'ok'" class="badge b-green">يعمل</span>
              <span v-else-if="row.state === 'fail'" class="badge b-red">متعطل</span>
              <span v-else class="badge b-gray">—</span>
            </li>
          </ul>
          <p class="mt-3 text-[12.5px] muted">
            يُجرى الفحص من الخادم نفسه. مراقبة التوفر من الخارج (كل 5 دقائق، مع التنبيه عند التوقف والعودة وقرب انتهاء شهادة TLS) تعمل في GitHub Actions، وتفاصيلها في دليل التشغيل.
          </p>
        </section>

        <section class="card" aria-label="الأحداث حسب النوع">
          <div class="card-head"><h3>آخر 7 أيام حسب النوع</h3></div>
          <p v-if="!typeCounts.length" class="muted text-[13px]">لا توجد أحداث في آخر 7 أيام.</p>
          <ul v-else class="grid gap-1.5">
            <li v-for="[t, count] in typeCounts" :key="t" class="flex items-center justify-between gap-3 text-[13.5px]">
              <button type="button" class="text-start underline-offset-2 hover:underline" @click="filterType(t)">{{ eventLabel(t) }}</button>
              <strong>{{ count }}</strong>
            </li>
          </ul>
          <div class="mt-3 flex flex-wrap gap-2">
            <NuxtLink to="/admin/ai-runs"><Button size="small" severity="secondary" outlined><AppIcon name="sparkles" :size="15" /> سجل AI</Button></NuxtLink>
            <NuxtLink to="/admin/ai-costs"><Button size="small" severity="secondary" outlined><AppIcon name="activity" :size="15" /> تكاليف AI</Button></NuxtLink>
          </div>
        </section>
      </div>

      <section id="security-events" class="card !p-0 overflow-hidden">
        <div class="card-head flex-wrap px-4 pt-4">
          <h3>الأحداث الأمنية <span class="muted text-[13px] font-normal">({{ total }})</span></h3>
          <div class="flex flex-wrap items-center gap-2">
            <Select v-model="type" :options="typeOptions" option-label="label" option-value="value" size="small" aria-label="النوع" class="max-w-[18rem]" />
            <SelectButton v-model="severity" :options="severityOptions" option-label="label" option-value="value" :allow-empty="false" size="small" aria-label="الخطورة" />
            <label class="flex items-center gap-1 text-[13px]">من <InputText v-model="from" type="date" size="small" aria-label="من تاريخ" /></label>
            <label class="flex items-center gap-1 text-[13px]">إلى <InputText v-model="to" type="date" size="small" aria-label="إلى تاريخ" /></label>
            <Button v-if="filtered" text size="small" severity="secondary" @click="clearFilters">مسح التصفية</Button>
          </div>
        </div>
        <DataTable :value="events" :loading="loading" data-key="id" lazy paginator :rows="50" :total-records="total" :first="(page - 1) * 50" @page="onPage">
          <template #empty><div class="py-8 text-center muted">لا توجد أحداث مطابقة.</div></template>
          <Column header="الوقت (الرياض)"><template #body="{ data: e }"><span :title="e.createdAt" class="whitespace-nowrap">{{ formatRiyadh(e.createdAt) }}</span></template></Column>
          <Column header="الخطورة"><template #body="{ data: e }"><span class="badge" :class="SEVERITY[e.severity as SecuritySeverity].badge">{{ SEVERITY[e.severity as SecuritySeverity].label }}</span></template></Column>
          <Column header="النوع"><template #body="{ data: e }">{{ eventLabel(e.type) }}</template></Column>
          <Column header="التفاصيل"><template #body="{ data: e }"><span class="text-[13px]">{{ describeEvent(e) }}</span></template></Column>
          <Column header="المستخدم">
            <template #body="{ data: e }">
              <template v-if="e.user">{{ e.user.name ?? '—' }} <span class="muted text-[12px]">({{ roleLabel(e.user.role) }})</span></template>
              <span v-else class="muted">—</span>
            </template>
          </Column>
          <Column header="IP"><template #body="{ data: e }"><span class="mono">{{ e.ip ?? '—' }}</span></template></Column>
          <Column header="" style="width: 8rem">
            <template #body="{ data: e }">
              <NuxtLink v-if="eventLink(e)" :to="eventLink(e)!.to" class="text-[13px] underline-offset-2 hover:underline">{{ eventLink(e)!.label }}</NuxtLink>
            </template>
          </Column>
        </DataTable>
      </section>
    </div>
  </div>
</template>
