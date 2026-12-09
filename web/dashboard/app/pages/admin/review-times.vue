<script setup lang="ts">
import type { InsightRange, ReviewTimes } from '~/types/api'

definePageMeta({ layout: 'panel' })
useHead({ title: 'زمن المراجعة — DentLegal' })

// How long submitted cases wait for a lawyer (submitted → claimed) and until approval (→ approved), per lawyer.
const api = useApi()
const toast = useToast()
const range = ref<InsightRange>('30d')
const data = ref<ReviewTimes | null>(null)
const loading = ref(true)

const ranges = [{ label: '7 أيام', value: '7d' }, { label: '30 يومًا', value: '30d' }, { label: '90 يومًا', value: '90d' }]

async function load() {
  loading.value = true
  try {
    data.value = await api.admin.reviewTimes(range.value)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
watch(range, load, { immediate: true })

function hours(h: number | null): string {
  if (h === null) return '—'
  if (h < 1) return `${Math.max(1, Math.round(h * 60))} د`
  if (h < 48) return `${h.toFixed(h < 10 ? 1 : 0)} س`
  return `${(h / 24).toFixed(1)} يوم`
}
const pair = (p: { p50: number | null; p90: number | null }) => `${hours(p.p50)} / ${hours(p.p90)}`
</script>

<template>
  <div>
    <PanelTopbar title="زمن المراجعة" crumb="لوحة الإدارة / الجودة">
      <template #actions>
        <MockDataBadge />
        <SelectButton v-model="range" :options="ranges" option-label="label" option-value="value" :allow-empty="false" size="small" aria-label="الفترة" />
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div v-if="data" class="grid gap-3.5 sm:grid-cols-2 xl:grid-cols-4">
        <KpiCard icon="hourglass" :value="data.queue.waiting" label="قضايا بانتظار محامٍ"
          :detail="data.queue.oldestWaitingHours === null ? 'لا شيء ينتظر' : `الأقدم منذ ${hours(data.queue.oldestWaitingHours)}`" />
        <KpiCard icon="briefcase" :value="data.queue.inReview" label="قيد المراجعة الآن" detail="استلمها محامٍ ولم تُعتمد" />
        <KpiCard icon="clock" :value="pair(data.hoursToClaim)" label="حتى الاستلام (p50 / p90)" detail="من إرسال الطبيب إلى استلام محامٍ" />
        <KpiCard icon="checkCircle" :value="pair(data.hoursToApprove)" label="حتى الاعتماد (p50 / p90)" :detail="`${data.approved} قضية اعتُمدت في الفترة`" />
      </div>

      <div class="card !p-0 overflow-hidden">
        <h3 class="border-b border-line p-4 font-bold">المحامون</h3>
        <DataTable :value="data?.lawyers ?? []" :loading="loading" data-key="id" size="small" sort-field="approved" :sort-order="-1">
          <template #empty><div class="py-10 text-center muted">لم تُعتمد قضايا في هذه الفترة.</div></template>
          <Column field="name" header="المحامي" />
          <Column field="approved" header="قضايا معتمدة" class="col-num" sortable />
          <Column field="reviewHoursP50" header="مدة المراجعة (p50)" class="col-num" sortable><template #body="{ data: l }">{{ hours(l.reviewHoursP50) }}</template></Column>
          <Column field="totalHoursP50" header="من الإرسال للاعتماد (p50)" class="col-num" sortable><template #body="{ data: l }">{{ hours(l.totalHoursP50) }}</template></Column>
        </DataTable>
      </div>

      <p class="text-xs leading-6 muted">
        «مدة المراجعة» من استلام المحامي إلى الاعتماد، و«من الإرسال للاعتماد» تشمل الانتظار في الطابور. الأزمنة بالساعات الفعلية وليست ساعات عمل.
      </p>
    </div>
  </div>
</template>
