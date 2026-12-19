<script setup lang="ts">
import type { DcProposalRow, DcProposalStatus } from '~/types/dc'

definePageMeta({ layout: 'panel' })
useHead({ title: 'اقتراحات الأطباء — DentLegal' })

// Doctors' customised blocks sent for the library (docs/dental-consent-api.md §10): the queue, and what was decided.
const route = useRoute()
const router = useRouter()
const api = useApi()
const toast = useToast()

const statuses = Object.keys(DC_PROPOSAL_STATUS) as DcProposalStatus[]
const statusOptions = dcOptions(DC_PROPOSAL_STATUS)
const fromQuery = () => (statuses.includes(route.query.status as DcProposalStatus) ? route.query.status as DcProposalStatus : 'pending')
const status = ref<DcProposalStatus>(fromQuery())
const rows = ref<DcProposalRow[]>([])
const loading = ref(true)

async function load() {
  loading.value = true
  try {
    rows.value = await api.dc.listProposals(status.value)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
onMounted(load)
// The status stays in the address, so «back» from a proposal returns to the same list.
watch(status, (s) => { router.replace({ query: s === 'pending' ? {} : { status: s } }); load() })

const open = (p: DcProposalRow) => navigateTo(`/admin/dc/proposals/${p.id}`)
</script>

<template>
  <div>
    <PanelTopbar title="اقتراحات الأطباء" crumb="لوحة الإدارة / الإقرارات">
      <template #actions>
        <MockDataBadge />
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div class="card !p-0 overflow-hidden">
        <div class="flex flex-wrap items-center gap-3 border-b border-line p-3">
          <SelectButton v-model="status" :options="statusOptions" option-label="label" option-value="value" :allow-empty="false" size="small" aria-label="حالة الاقتراح" />
          <span class="grow" />
          <span v-if="!loading" class="text-[12.5px] muted">{{ rows.length }} اقتراح</span>
        </div>
        <DataTable :value="rows" :loading="loading" data-key="id" row-hover class="cursor-pointer" @row-click="(e) => open(e.data as DcProposalRow)">
          <template #empty><div class="py-10 text-center muted">{{ status === 'pending' ? 'لا توجد اقتراحات بانتظار القرار.' : 'لا توجد اقتراحات بهذه الحالة.' }}</div></template>
          <Column header="القالب" class="min-w-60">
            <template #body="{ data }">
              <NuxtLink :to="`/admin/dc/proposals/${data.id}`" class="link font-semibold" @click.stop>{{ data.template.titleAr }}</NuxtLink>
              <div class="text-xs muted"><span class="mono">{{ data.template.code }}</span><template v-if="data.baseVersion"> · <span class="num">v{{ data.baseVersion.versionNo }}</span></template></div>
            </template>
          </Column>
          <Column header="رقم الإقرار" class="whitespace-nowrap"><template #body="{ data }"><span v-if="data.consent" class="mono">{{ data.consent.number }}</span><span v-else class="faint">—</span></template></Column>
          <Column header="الطبيب" class="whitespace-nowrap">
            <template #body="{ data }">
              <div>{{ data.doctor.name }}</div>
              <div v-if="data.clinic" class="text-xs muted">{{ data.clinic.name }}</div>
            </template>
          </Column>
          <Column header="أُرسل"><template #body="{ data }"><DualDate :value="data.submittedAt" with-time /></template></Column>
          <Column header="الأقسام" class="col-num"><template #body="{ data }"><span class="num">{{ data.blocksCount }}</span></template></Column>
          <Column header="ملاحظة الطبيب">
            <template #body="{ data }"><span v-if="data.note" class="clamp">{{ data.note }}</span><span v-else class="faint">—</span></template>
          </Column>
          <Column v-if="status !== 'pending'" header="القرار" class="min-w-56">
            <template #body="{ data }">
              <span class="badge" :class="DC_PROPOSAL_STATUS[data.status as DcProposalStatus].cls">{{ DC_PROPOSAL_STATUS[data.status as DcProposalStatus].label }}</span>
              <div v-if="data.decidedAt" class="mt-1 text-xs muted"><DualDate :value="data.decidedAt" inline /><template v-if="data.decidedBy"> · {{ data.decidedBy.name }}</template></div>
              <div v-if="data.decisionNote" class="clamp text-xs">{{ data.decisionNote }}</div>
            </template>
          </Column>
          <Column header="" class="w-px whitespace-nowrap">
            <template #body="{ data }"><Button size="small" text :label="data.status === 'pending' ? 'مراجعة' : 'عرض'" @click.stop="open(data)" /></template>
          </Column>
        </DataTable>
      </div>
      <div class="alert teal"><AppIcon name="info" class="mt-1 shrink-0" />
        <div>يرسل الطبيب من إقرار مخصَّص الأقسامَ التي عدّلها مقترحًا اعتمادها في القالب. القبول يُنشئ إصدار مسودة جديدًا بالنص المقترح ولا يُنشر شيء؛ تراجع المسودة وتنشرها من محرر الإصدار كالمعتاد.</div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.clamp { display: -webkit-box; -webkit-line-clamp: 2; -webkit-box-orient: vertical; overflow: hidden; line-height: 1.7; }
</style>
