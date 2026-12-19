<script setup lang="ts">
import type { DcAuditRow, DcChainResult } from '~/types/dcOversight'
import { ApiError } from '~/types/client'

definePageMeta({ layout: 'panel' })
useHead({ title: 'سجل الإقرارات — DentLegal' })

// The consent event trail across clinics, and the hash-chain check of one consent (docs/dental-consent-api.md §8.6,
// §12.5). Events carry ids, codes and counts only; no patient appears here.
const api = useApi()
const toast = useToast()
const route = useRoute()
const router = useRouter()

const queryStr = (k: string) => (typeof route.query[k] === 'string' ? route.query[k] as string : '')
const parseDay = (v: string) => (/^\d{4}-\d{2}-\d{2}$/.test(v) ? new Date(`${v}T00:00:00`) : null)
const filters = reactive({
  consentNumber: queryStr('consent_number'),
  events: queryStr('event') ? queryStr('event').split(',') : [] as string[],
  from: parseDay(queryStr('from')),
  to: parseDay(queryStr('to')),
})
// One option per step: `finalised` is the older spelling of `finalized` and is asked for with it.
const eventOptions = Object.entries(DC_EVENT_LABELS).filter(([k]) => k !== 'finalised').map(([value, label]) => ({ value, label }))

const rows = ref<DcAuditRow[]>([])
const nextCursor = ref<string | null>(null)
const loading = ref(true)
const loadingMore = ref(false)
const invalid = ref<string | null>(null)
let seq = 0

const current = () => ({
  consentNumber: filters.consentNumber.trim() || null,
  events: filters.events,
  from: filters.from ? localIsoDate(filters.from) : null,
  to: filters.to ? localIsoDate(filters.to) : null,
})

async function load(more = false) {
  const mine = ++seq
  invalid.value = null
  const f = current()
  if (f.from && f.to && f.to < f.from) {
    invalid.value = 'تاريخ النهاية قبل تاريخ البداية.'
    loading.value = false
    rows.value = []
    nextCursor.value = null
    return
  }
  if (more) loadingMore.value = true
  else loading.value = true
  try {
    const page = await api.dcOversight.listAudit(f, more ? nextCursor.value : null)
    if (mine !== seq) return
    rows.value = more ? [...rows.value, ...page.rows] : page.rows
    nextCursor.value = page.nextCursor
  } catch (e) {
    if (mine !== seq) return
    if (e instanceof ApiError && e.code === 'validation_failed') invalid.value = errorMessage(e)
    else toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    if (mine === seq) { loading.value = false; loadingMore.value = false }
  }
}
onMounted(() => load())

let timer: ReturnType<typeof setTimeout> | null = null
watch(() => [filters.consentNumber, filters.events.join(','), filters.from?.getTime(), filters.to?.getTime()], () => {
  if (timer) clearTimeout(timer)
  timer = setTimeout(() => {
    const f = current()
    router.replace({ query: Object.fromEntries(Object.entries({ consent_number: f.consentNumber?.toUpperCase(), event: f.events.join(','), from: f.from, to: f.to }).filter(([, v]) => !!v)) })
    load()
  }, 300)
})

const hasFilters = computed(() => !!(filters.consentNumber.trim() || filters.events.length || filters.from || filters.to))
function clearFilters() {
  filters.consentNumber = ''
  filters.events = []
  filters.from = null
  filters.to = null
}

// ---- chain check ----
const chainNumber = ref(queryStr('consent_number'))
const chain = ref<DcChainResult | null>(null)
const chainError = ref<string | null>(null)
const checking = ref(false)
const chainCard = ref<HTMLElement | null>(null)

async function checkChain(number = chainNumber.value) {
  const n = number.trim().toUpperCase()
  chainNumber.value = n
  chain.value = null
  chainError.value = null
  if (!/^[A-Z0-9-]{1,40}$/.test(n)) {
    chainError.value = 'اكتب رقم الإقرار كما يظهر في المستند، مثل DC-2026-000123.'
    return
  }
  checking.value = true
  try {
    chain.value = await api.dcOversight.checkChain(n)
  } catch (e) {
    chainError.value = e instanceof ApiError && e.code === 'not_found' ? `لا يوجد إقرار بالرقم ${n}.` : errorMessage(e)
  } finally {
    checking.value = false
  }
}
function checkRow(r: DcAuditRow) {
  chainCard.value?.scrollIntoView({ behavior: 'smooth', block: 'start' })
  checkChain(r.consentNumber)
}

const nf = new Intl.NumberFormat('en-US')
</script>

<template>
  <div>
    <PanelTopbar title="سجل الإقرارات" crumb="لوحة الإدارة / الإقرارات">
      <template #actions>
        <MockDataBadge />
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <section ref="chainCard" class="card">
        <div class="card-head"><h3>التحقق من سلسلة إقرار</h3></div>
        <p class="m-0 mb-3 text-[13px] muted">كل حدث في سجل الإقرار يحمل بصمة تشمل بصمة الحدث الذي قبله. التحقق يعيد حساب البصمات بالترتيب، فيكشف أي حدث عُدِّل أو حُذف بعد تسجيله.</p>
        <form class="flex flex-wrap items-start gap-2" novalidate @submit.prevent="checkChain()">
          <InputText v-model="chainNumber" dir="ltr" class="mono w-full sm:w-64" placeholder="DC-2026-000123" aria-label="رقم الإقرار" maxlength="40" />
          <Button type="submit" size="small" :loading="checking"><AppIcon name="shield" :size="16" /> تحقق من السلسلة</Button>
        </form>
        <div v-if="chainError" class="alert amber mt-3" role="status"><AppIcon name="alert" class="mt-1 shrink-0" /><div>{{ chainError }}</div></div>
        <div v-else-if="chain && chain.ok" class="alert green mt-3" role="status" data-chain="ok">
          <AppIcon name="checkCircle" :size="22" class="shrink-0" />
          <div>
            <div class="text-[14.5px] font-bold">السلسلة سليمة</div>
            <div>الإقرار <span class="mono">{{ chain.consentNumber }}</span> · {{ chain.clinicName }}: تحققنا من <span class="num">{{ nf.format(chain.checked) }}</span> حدثًا بالترتيب، وكل بصمة تطابق محتوى حدثها والحدث الذي قبله.</div>
          </div>
        </div>
        <div v-else-if="chain" class="alert red mt-3" role="alert" data-chain="broken">
          <AppIcon name="alert" :size="22" class="shrink-0" />
          <div>
            <div class="text-[14.5px] font-bold">السلسلة مكسورة</div>
            <div>الإقرار <span class="mono">{{ chain.consentNumber }}</span> · {{ chain.clinicName }}: {{ dcLabel(DC_CHAIN_REASON, chain.reason ?? 'no_events') }}</div>
            <div class="mt-1 text-[12.5px]">
              أول حدث مكسور: <span class="num font-semibold">{{ chain.firstBreakId !== null ? `#${chain.firstBreakId}` : '—' }}</span> ·
              سليم قبله: <span class="num">{{ nf.format(chain.checked) }}</span> من <span class="num">{{ nf.format(chain.events) }}</span> حدثًا.
              لا تعدّل شيئًا؛ أبلغ فريق الأمن واحتفظ بنسخة من هذه النتيجة.
            </div>
          </div>
        </div>
      </section>

      <div class="card !p-0 overflow-hidden">
        <div class="flex flex-wrap items-end gap-2 border-b border-line p-3">
          <div class="flex flex-col gap-1">
            <label class="text-[12px] font-semibold muted" for="dc-audit-number">رقم الإقرار</label>
            <InputText id="dc-audit-number" v-model="filters.consentNumber" dir="ltr" class="mono w-48" placeholder="DC-2026-…" maxlength="40" />
          </div>
          <div class="flex flex-col gap-1">
            <label class="text-[12px] font-semibold muted" for="dc-audit-events">الحدث</label>
            <MultiSelect v-model="filters.events" input-id="dc-audit-events" :options="eventOptions" option-label="label" option-value="value" placeholder="كل الأحداث" filter :max-selected-labels="2" selected-items-label="{0} أحداث" class="w-56" />
          </div>
          <div class="flex flex-col gap-1">
            <label class="text-[12px] font-semibold muted" for="dc-audit-from">من</label>
            <DatePicker v-model="filters.from" input-id="dc-audit-from" date-format="yy-mm-dd" show-icon show-button-bar class="w-40" />
          </div>
          <div class="flex flex-col gap-1">
            <label class="text-[12px] font-semibold muted" for="dc-audit-to">إلى</label>
            <DatePicker v-model="filters.to" input-id="dc-audit-to" date-format="yy-mm-dd" show-icon show-button-bar class="w-40" />
          </div>
          <Button v-if="hasFilters" size="small" text label="مسح المرشحات" @click="clearFilters" />
          <span class="grow" />
          <span v-if="!loading" class="pb-2 text-[12.5px] muted"><span class="num">{{ nf.format(rows.length) }}</span> حدث معروض<template v-if="nextCursor"> · يوجد المزيد</template></span>
        </div>
        <div v-if="invalid" class="alert amber m-3"><AppIcon name="alert" class="mt-1 shrink-0" /><div>{{ invalid }}</div></div>
        <DataTable :value="rows" :loading="loading" data-key="id" row-hover>
          <template #empty><div class="py-10 text-center muted">{{ hasFilters ? 'لا توجد أحداث مطابقة.' : 'لا توجد أحداث بعد.' }}</div></template>
          <Column header="الوقت"><template #body="{ data }"><DualDate :value="data.occurredAt" with-time /></template></Column>
          <Column header="الإقرار" class="whitespace-nowrap">
            <template #body="{ data }">
              <button type="button" class="link mono cursor-pointer border-0 bg-transparent p-0" :title="`عرض أحداث ${data.consentNumber} فقط`" @click="filters.consentNumber = data.consentNumber">{{ data.consentNumber }}</button>
              <div class="text-xs muted num">#{{ data.id }}</div>
            </template>
          </Column>
          <Column header="العيادة" class="min-w-48"><template #body="{ data }">{{ data.clinicName }}</template></Column>
          <Column header="الحدث"><template #body="{ data }"><span class="badge" :class="dcEventClass(data.event)">{{ dcLabel(DC_EVENT_LABELS, data.event) }}</span></template></Column>
          <Column header="المنفّذ" class="min-w-44">
            <template #body="{ data }">
              <template v-if="data.actor">
                <div>{{ data.actor.name ?? '—' }}</div>
                <div v-if="data.actor.role" class="text-xs muted">{{ dcLabel(DC_ACTOR_ROLE, data.actor.role) }}</div>
              </template>
              <span v-else class="faint">النظام</span>
            </template>
          </Column>
          <Column header="التفاصيل" class="min-w-48 max-w-72">
            <template #body="{ data }">
              <div v-if="Object.keys(data.metadata).length" class="flex flex-wrap gap-1">
                <span v-for="p in metadataPairs(data.metadata)" :key="p.key" class="meta" :title="typeof data.metadata[p.key] === 'string' ? String(data.metadata[p.key]) : undefined"><span class="k">{{ p.key }}</span> {{ p.value }}</span>
              </div>
              <span v-else class="faint">—</span>
            </template>
          </Column>
          <Column header="" class="w-px whitespace-nowrap">
            <template #body="{ data }"><Button size="small" text label="تحقق" :aria-label="`تحقق من سلسلة ${data.consentNumber}`" @click="checkRow(data)" /></template>
          </Column>
        </DataTable>
        <div v-if="nextCursor && !loading" class="flex justify-center border-t border-line p-3">
          <Button size="small" severity="secondary" outlined :loading="loadingMore" label="عرض المزيد" @click="load(true)" />
        </div>
      </div>
      <div class="alert teal"><AppIcon name="info" class="mt-1 shrink-0" />
        <div>الأيام بتوقيت الرياض، ويشمل «إلى» اليوم كله. التفاصيل معرّفات ورموز وأعداد فقط، ولا تحمل أسماء أو بيانات مرضى.</div>
      </div>
    </div>
  </div>
</template>

<style scoped>
.meta { direction: ltr; unicode-bidi: isolate; font-family: ui-monospace, Consolas, monospace; font-size: 11.5px; background: var(--bg-2); color: var(--ink-2); border-radius: 6px; padding: 0 6px; line-height: 1.9; max-width: 100%; overflow-wrap: anywhere; }
.meta .k { color: var(--muted); }
</style>
