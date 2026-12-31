<script setup lang="ts">
import type { DcConsentStatus, DcFileKind, DcOverview } from '~/types/dcOversight'

definePageMeta({ layout: 'panel' })
useHead({ title: 'نظرة عامة على الإقرارات — DentLegal' })

// Dental Consent across all clinics (docs/dental-consent-api.md §12.5): counts only, no patient data.
const api = useApi()
const toast = useToast()
const data = ref<DcOverview | null>(null)
const failed = ref(false)

async function load() {
  failed.value = false
  try {
    data.value = await api.dcOversight.overview()
  } catch (e) {
    failed.value = true
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  }
}
onMounted(load)

const nf = new Intl.NumberFormat('en-US')
const n = (v: number) => nf.format(v)

// Known statuses in the life-cycle order of §9.1, then anything newer the server sends.
const statusRows = computed(() => {
  const by = data.value?.consentsByStatus ?? {}
  const keys = [...Object.keys(DC_CONSENT_STATUS), ...Object.keys(by).filter((k) => !(k in DC_CONSENT_STATUS))]
  const total = Object.values(by).reduce((a, b) => a + b, 0)
  return {
    total,
    rows: keys.map((key) => {
      const known = DC_CONSENT_STATUS[key as DcConsentStatus]
      const count = by[key] ?? 0
      return { key, label: known?.label ?? key, color: known?.color ?? '#9fb2b8', count, share: total ? count / total : 0 }
    }),
  }
})

const kindRows = computed(() => {
  const by = data.value?.storage.byKind ?? {}
  const keys = [...Object.keys(DC_FILE_KIND), ...Object.keys(by).filter((k) => !(k in DC_FILE_KIND))]
  const total = data.value?.storage.bytes ?? 0
  return keys.map((key) => {
    const known = DC_FILE_KIND[key as DcFileKind]
    const v = by[key] ?? { files: 0, bytes: 0 }
    return { key, label: known?.label ?? key, hint: known?.hint ?? '', files: v.files, bytes: v.bytes, share: total ? v.bytes / total : 0 }
  }).sort((a, b) => b.bytes - a.bytes)
})

const inProgress = computed(() => {
  const by = data.value?.consentsByStatus ?? {}
  return (by.awaiting_patient_review ?? 0) + (by.awaiting_signature ?? 0) + (by.awaiting_doctor_finalization ?? 0)
})
</script>

<template>
  <div>
    <PanelTopbar title="نظرة عامة على الإقرارات" crumb="لوحة الإدارة / الإقرارات">
      <template #actions>
        <MockDataBadge />
        <Button size="small" severity="secondary" outlined :disabled="!data && !failed" @click="load"><AppIcon name="refresh" :size="16" /> تحديث</Button>
      </template>
    </PanelTopbar>

    <div v-if="!data && !failed" class="flex justify-center py-16"><ProgressSpinner style="width: 40px; height: 40px" /></div>
    <div v-else-if="!data" class="p-6"><div class="alert red"><AppIcon name="alert" class="mt-1 shrink-0" /><div>تعذّر تحميل الأرقام. حاول مرة أخرى.</div></div></div>
    <div v-else class="flex flex-col gap-4 p-6">
      <div class="grid gap-3.5 sm:grid-cols-2 xl:grid-cols-4">
        <KpiCard icon="building" :value="n(data.clinics)" label="العيادات" :detail="`${n(data.doctors)} طبيب · ${n(data.staff)} موظف`" />
        <KpiCard icon="fileCheck" :value="n(data.signedLast30Days)" label="إقرارات وُقّعت في آخر 30 يومًا" :detail="`${n(data.consentsByStatus.signed ?? 0)} موقَّع إجمالًا`" />
        <KpiCard icon="hourglass" :value="n(inProgress)" label="إقرارات قيد التوقيع" detail="بانتظار المريض أو اعتماد الطبيب" />
        <NuxtLink to="/admin/dc/proposals" class="kpi-link" aria-label="اقتراحات الأطباء بانتظار القرار">
          <KpiCard icon="pen" :value="n(data.pendingProposals)" label="اقتراحات بانتظار القرار" detail="فتح قائمة الاقتراحات ←" />
        </NuxtLink>
      </div>

      <div class="grid gap-4 xl:grid-cols-2">
        <section class="card">
          <div class="card-head"><h3>الإقرارات حسب الحالة</h3><span class="text-[12.5px] muted"><span class="num">{{ n(statusRows.total) }}</span> إقرار</span></div>
          <div class="stack" role="img" :aria-label="statusRows.rows.map((r) => `${r.label}: ${r.count}`).join('، ')">
            <span v-for="r in statusRows.rows.filter((x) => x.count > 0)" :key="r.key" :style="{ width: `${r.share * 100}%`, background: r.color }" />
          </div>
          <table class="tbl mt-3">
            <thead><tr><th>الحالة</th><th class="c">العدد</th><th class="c">النسبة</th></tr></thead>
            <tbody>
              <tr v-for="r in statusRows.rows" :key="r.key" :class="{ zero: r.count === 0 }">
                <td><span class="dot" :style="{ background: r.color }" />{{ r.label }}</td>
                <td class="c num">{{ n(r.count) }}</td>
                <td class="c num">{{ percent(r.share, r.share > 0 && r.share < 0.01 ? 1 : 0) }}</td>
              </tr>
            </tbody>
          </table>
        </section>

        <section class="card">
          <div class="card-head"><h3>التخزين حسب النوع</h3><span class="text-[12.5px] muted"><span class="size">{{ formatBytes(data.storage.bytes) }}</span> في <span class="num">{{ n(data.storage.files) }}</span> ملف</span></div>
          <table class="tbl">
            <thead><tr><th>النوع</th><th class="c">الملفات</th><th class="c">الحجم</th><th class="hidden w-[28%] sm:table-cell"><span class="sr-only">الحصة</span></th></tr></thead>
            <tbody>
              <tr v-for="k in kindRows" :key="k.key" :class="{ zero: k.files === 0 }">
                <td><div class="font-semibold">{{ k.label }}</div><div v-if="k.hint" class="text-[11.5px] muted">{{ k.hint }}</div></td>
                <td class="c num">{{ n(k.files) }}</td>
                <td class="c size">{{ formatBytes(k.bytes) }}</td>
                <td class="hidden sm:table-cell"><div class="bar"><span :style="{ width: `${Math.max(k.share * 100, k.bytes ? 1 : 0)}%` }" /></div></td>
              </tr>
            </tbody>
          </table>
        </section>
      </div>

      <div class="alert teal"><AppIcon name="shield" class="mt-1 shrink-0" />
        <div>هذه الصفحة أعداد فقط: لا تظهر فيها أسماء المرضى ولا بياناتهم. كل فتح لصفحات الإشراف يُسجَّل في سجل التدقيق.</div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.kpi-link { display: block; color: inherit; text-decoration: none; border-radius: 16px; }
.kpi-link:hover :deep(.kpi), .kpi-link:focus-visible :deep(.kpi) { border-color: var(--teal-300); box-shadow: var(--shadow-sm); }
.kpi-link :deep(.kpi .d) { color: var(--teal-700); }
.stack { display: flex; height: 14px; border-radius: 999px; overflow: hidden; background: var(--bg-2); gap: 2px; }
.stack span { display: block; min-width: 4px; }
.tbl { width: 100%; border-collapse: collapse; font-size: 13.5px; }
.tbl th { text-align: start; font-size: 12px; font-weight: 600; color: var(--muted); padding: 6px 8px; border-bottom: 1px solid var(--line); }
.tbl td { padding: 8px; border-bottom: 1px solid var(--line); vertical-align: middle; }
.tbl tr:last-child td { border-bottom: 0; }
.tbl .c { text-align: center; white-space: nowrap; }
.size { font-variant-numeric: tabular-nums; white-space: nowrap; }
.tbl tr.zero td { color: var(--faint); }
.dot { display: inline-block; width: 10px; height: 10px; border-radius: 50%; margin-inline-end: 8px; vertical-align: middle; }
.bar { height: 8px; border-radius: 999px; background: var(--bg-2); overflow: hidden; }
.bar span { display: block; height: 100%; background: var(--teal-600); border-radius: 999px; }
</style>
