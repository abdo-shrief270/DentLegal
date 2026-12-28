<script setup lang="ts">
import type { DcClinicRow } from '~/types/dcOversight'

definePageMeta({ layout: 'panel' })
useHead({ title: 'العيادات — DentLegal' })

// Every clinic on Dental Consent with its counts (docs/dental-consent-api.md §12.5), newest first, a page at a time.
const api = useApi()
const auth = useAuthStore()
const canManage = computed(() => auth.can('admin.clinics.manage'))
const toast = useToast()
const confirm = useConfirm()
const route = useRoute()
const router = useRouter()

const q = ref(typeof route.query.q === 'string' ? route.query.q : '')
const rows = ref<DcClinicRow[]>([])
const nextCursor = ref<string | null>(null)
const loading = ref(true)
const loadingMore = ref(false)
let seq = 0

async function load(more = false) {
  const mine = ++seq
  if (more) loadingMore.value = true
  else loading.value = true
  try {
    const page = await api.dcOversight.listClinics(q.value, more ? nextCursor.value : null)
    if (mine !== seq) return // a newer search answered first
    rows.value = more ? [...rows.value, ...page.rows] : page.rows
    nextCursor.value = page.nextCursor
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    if (mine === seq) { loading.value = false; loadingMore.value = false }
  }
}
onMounted(() => load())

let timer: ReturnType<typeof setTimeout> | null = null
watch(q, (v) => {
  if (timer) clearTimeout(timer)
  timer = setTimeout(() => { router.replace({ query: v.trim() ? { q: v.trim() } : {} }); load() }, 300)
})

// A demo clinic may use draft templates and its documents carry the demo watermark (§6.6): for the store-review and
// acceptance demo accounts with synthetic patients only, never a clinic with real patients.
const saving = ref<string | null>(null)
function toggleDemo(row: DcClinicRow) {
  const on = !row.isDemo
  confirm.require({
    header: on ? 'تحويلها إلى عيادة عرض توضيحي' : 'إلغاء العرض التوضيحي',
    message: on
      ? `ستستخدم «${row.nameAr}» النماذج غير المعتمدة (المسودات)، وتحمل إقراراتها الجديدة علامة «عرض توضيحي». لحسابات المراجعة والعرض ببيانات مرضى وهمية فقط، وليس لعيادة فيها مرضى حقيقيون.`
      : `ستعود «${row.nameAr}» إلى النماذج المعتمدة فقط. الإقرارات السابقة تبقى بعلامة العرض التوضيحي.`,
    acceptProps: { label: on ? 'تحويل' : 'إلغاء العرض التوضيحي', severity: on ? 'warn' : 'primary' },
    rejectProps: { label: 'تراجع', severity: 'secondary', outlined: true },
    accept: async () => {
      saving.value = row.id
      try {
        row.isDemo = await api.dcOversight.setClinicDemo(row.id, on)
        toast.add({ severity: 'success', summary: row.isDemo ? 'أصبحت عيادة عرض توضيحي.' : 'أُلغي العرض التوضيحي.', life: 3000 })
      } catch (e) {
        toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
      } finally {
        saving.value = null
      }
    },
  })
}

const nf = new Intl.NumberFormat('en-US')
const CLINIC_STATUS: Record<string, { label: string; cls: string }> = {
  active: { label: 'نشطة', cls: 'b-green' },
  suspended: { label: 'موقوفة', cls: 'b-red' },
}
</script>

<template>
  <div>
    <PanelTopbar title="العيادات" crumb="لوحة الإدارة / الإقرارات">
      <template #actions>
        <MockDataBadge />
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div class="card !p-0 overflow-hidden">
        <div class="flex flex-wrap items-center gap-3 border-b border-line p-3">
          <IconField class="w-full sm:w-80">
            <InputIcon><AppIcon name="search" :size="16" /></InputIcon>
            <InputText v-model="q" placeholder="بحث باسم العيادة (عربي أو إنجليزي)" aria-label="بحث باسم العيادة" class="w-full" maxlength="100" />
          </IconField>
          <span class="grow" />
          <span v-if="!loading" class="text-[12.5px] muted">
            <span class="num">{{ nf.format(rows.length) }}</span> عيادة معروضة<template v-if="nextCursor"> · يوجد المزيد</template>
          </span>
        </div>
        <DataTable :value="rows" :loading="loading" data-key="id" row-hover>
          <template #empty><div class="py-10 text-center muted">{{ q.trim() ? 'لا توجد عيادة بهذا الاسم.' : 'لا توجد عيادات بعد.' }}</div></template>
          <Column header="العيادة" class="min-w-64">
            <template #body="{ data }">
              <div class="flex flex-wrap items-center gap-1.5">
                <span class="font-semibold">{{ data.nameAr }}</span>
                <span v-if="data.isDemo" class="badge b-amber">عرض توضيحي</span>
              </div>
              <div v-if="data.nameEn" class="text-xs muted" dir="ltr" lang="en" style="text-align: start">{{ data.nameEn }}</div>
            </template>
          </Column>
          <Column header="المدينة" class="whitespace-nowrap"><template #body="{ data }">{{ data.city ?? '—' }}</template></Column>
          <Column header="الحالة">
            <template #body="{ data }"><span class="badge" :class="CLINIC_STATUS[data.status]?.cls ?? 'b-gray'">{{ CLINIC_STATUS[data.status]?.label ?? data.status }}</span></template>
          </Column>
          <Column header="الأعضاء" class="col-num"><template #body="{ data }"><span class="num" title="الأعضاء النشطون: أطباء وموظفون">{{ nf.format(data.membersCount) }}</span></template></Column>
          <Column header="الأطباء" class="col-num"><template #body="{ data }"><span class="num">{{ nf.format(data.doctorsCount) }}</span></template></Column>
          <Column header="الإقرارات" class="col-num"><template #body="{ data }"><span class="num">{{ nf.format(data.consentsCount) }}</span></template></Column>
          <Column header="التخزين" class="col-num"><template #body="{ data }"><span class="whitespace-nowrap tabular-nums" :title="`${nf.format(data.storageBytes)} بايت`">{{ formatBytes(data.storageBytes) }}</span></template></Column>
          <Column header="أُضيفت"><template #body="{ data }"><DualDate v-if="data.createdAt" :value="data.createdAt" /><span v-else class="faint">—</span></template></Column>
          <Column header="" class="whitespace-nowrap">
            <template #body="{ data }">
              <Button
                v-if="canManage" size="small" text :severity="data.isDemo ? 'secondary' : 'warn'" :loading="saving === data.id"
                :label="data.isDemo ? 'إلغاء العرض التوضيحي' : 'عرض توضيحي'" :data-testid="`clinic-demo-${data.id}`"
                @click="toggleDemo(data)"
              />
            </template>
          </Column>
        </DataTable>
        <div v-if="nextCursor && !loading" class="flex justify-center border-t border-line p-3">
          <Button size="small" severity="secondary" outlined :loading="loadingMore" label="عرض المزيد" @click="load(true)" />
        </div>
      </div>
      <div class="alert teal"><AppIcon name="info" class="mt-1 shrink-0" />
        <div>عيادة «العرض التوضيحي» تستخدم المسودات وتحمل إقراراتها علامة العرض، لحسابات مراجعة المتاجر والعرض ببيانات وهمية فقط. الأعضاء هم الأطباء والموظفون النشطون في العيادة؛ الأطباء يشملون المالك والمدير. التخزين مجموع ملفات العيادة في المخزن: ملفات PDF الموقعة وأوراق الفحص والشعارات وصور التوقيع المؤقتة.</div>
      </div>
    </div>
  </div>
</template>
