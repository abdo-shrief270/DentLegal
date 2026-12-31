<script setup lang="ts">
import type { NdaAcceptanceRow, NdaDraftInput, NdaVersionRow } from '~/types/nda'

definePageMeta({ layout: 'panel' })
useHead({ title: 'اتفاقية عدم الإفصاح — DentLegal' })

// «اتفاقية عدم الإفصاح» (docs/nda-api.md): the admin writes the text, publishes it, and every dentist accepts the
// current version before using the app; the acceptance time is recorded on the server.
const api = useApi()
const toast = useToast()
const confirm = useConfirm()

const versions = ref<NdaVersionRow[]>([])
const dentistsCount = ref(0)
const loading = ref(true)
const acceptances = ref<NdaAcceptanceRow[]>([])
const acceptancesLoading = ref(false)
const filterVersion = ref<string | null>(null)
const search = ref('')

const current = computed(() => versions.value.find((v) => v.status === 'current') ?? null)
const draft = computed(() => versions.value.find((v) => v.status === 'draft') ?? null)

// The editor holds the draft being written; `editing` without a draft id means it is not saved yet.
const editing = ref(false)
const form = reactive<NdaDraftInput>({ title: '', bodyAr: '', bodyEn: null })
const saving = ref(false)
const publishing = ref(false)
const preview = ref(false)
const problem = computed(() => draftProblem(form))
const dirty = ref(false)
watch(form, () => { dirty.value = true }, { deep: true })

const viewing = ref<NdaVersionRow | null>(null)

const notify = (e: unknown) => toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })

async function load() {
  loading.value = true
  try {
    const overview = await api.nda.versions()
    versions.value = overview.versions
    dentistsCount.value = overview.dentistsCount
    if (draft.value && !editing.value) openEditor(draft.value)
  } catch (e) {
    notify(e)
  } finally {
    loading.value = false
  }
}

async function loadAcceptances() {
  acceptancesLoading.value = true
  try {
    acceptances.value = await api.nda.acceptances({ versionId: filterVersion.value, q: search.value })
  } catch (e) {
    notify(e)
  } finally {
    acceptancesLoading.value = false
  }
}

onMounted(() => Promise.all([load(), loadAcceptances()]))
watch(filterVersion, loadAcceptances)

function openEditor(from: Pick<NdaVersionRow, 'title' | 'bodyAr' | 'bodyEn'> | null) {
  Object.assign(form, { title: from?.title ?? 'اتفاقية عدم الإفصاح', bodyAr: from?.bodyAr ?? '', bodyEn: from?.bodyEn ?? null })
  editing.value = true
  preview.value = false
  nextTick(() => { dirty.value = false })
}

/** Saves the draft (creates it the first time) and returns it. */
async function save(): Promise<NdaVersionRow | null> {
  if (problem.value) return null
  saving.value = true
  try {
    const input = cleanDraft(form)
    const saved = draft.value ? await api.nda.updateDraft(draft.value.id, input) : await api.nda.createDraft(input)
    dirty.value = false
    await load()
    toast.add({ severity: 'success', summary: `حُفظت مسودة الإصدار ${saved.version}.`, life: 3000 })
    return saved
  } catch (e) {
    notify(e)
    return null
  } finally {
    saving.value = false
  }
}

function publish() {
  if (problem.value) return
  confirm.require({
    header: 'نشر الاتفاقية',
    message: current.value
      ? `سيصبح هذا النص الإصدار الحالي بدل الإصدار ${current.value.version}، وسيُطلب من جميع الأطباء قراءته والموافقة عليه من جديد قبل متابعة استخدام التطبيق. لا يمكن تعديل الإصدار بعد نشره.`
      : 'سيُطلب من جميع الأطباء قراءة الاتفاقية والموافقة عليها قبل متابعة استخدام التطبيق. لا يمكن تعديل الإصدار بعد نشره.',
    acceptProps: { label: 'نشر', severity: 'danger' },
    rejectProps: { label: 'إلغاء', severity: 'secondary', outlined: true },
    accept: async () => {
      publishing.value = true
      try {
        const saved = !draft.value || dirty.value ? await save() : draft.value
        if (!saved) return
        const published = await api.nda.publish(saved.id)
        editing.value = false
        await Promise.all([load(), loadAcceptances()])
        toast.add({ severity: 'success', summary: `نُشر الإصدار ${published.version}. سيوافق عليه الأطباء عند فتح التطبيق.`, life: 5000 })
      } catch (e) {
        notify(e)
      } finally {
        publishing.value = false
      }
    },
  })
}

function discard() {
  if (!draft.value) {
    editing.value = false
    return
  }
  const id = draft.value.id
  confirm.require({
    header: 'حذف المسودة',
    message: 'ستُحذف المسودة غير المنشورة. لا يتأثر الإصدار الحالي.',
    acceptProps: { label: 'حذف', severity: 'danger' },
    rejectProps: { label: 'إلغاء', severity: 'secondary', outlined: true },
    accept: async () => {
      try {
        await api.nda.deleteDraft(id)
        editing.value = false
        await load()
      } catch (e) {
        notify(e)
      }
    },
  })
}

function showAcceptances(v: NdaVersionRow) {
  filterVersion.value = v.id
  document.getElementById('nda-acceptances')?.scrollIntoView({ behavior: 'smooth' })
}

const versionOptions = computed(() => [
  { label: 'كل الإصدارات', value: null },
  ...versions.value.filter((v) => v.status !== 'draft').map((v) => ({ label: `الإصدار ${v.version}${v.status === 'current' ? ' (الحالي)' : ''}`, value: v.id })),
])

function exportCsv() {
  downloadCsv('dentlegal-nda-acceptances.csv', NDA_CSV_HEADER, acceptanceCsvRows(acceptances.value))
}

const shortHash = (h: string | null) => (h ? `${h.slice(0, 12)}…` : '—')
</script>

<template>
  <div>
    <PanelTopbar title="اتفاقية عدم الإفصاح" crumb="لوحة الإدارة / المحتوى">
      <template #actions>
        <MockDataBadge />
        <Button v-if="!editing && !draft" size="small" @click="openEditor(current)"><AppIcon name="plus" :size="16" /> مسودة جديدة</Button>
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div class="alert blue">
        <AppIcon name="info" class="mt-1 shrink-0" />
        <div>
          يقرأ الطبيب الإصدار الحالي في التطبيق ويوافق عليه قبل متابعة الاستخدام، وتُسجَّل الموافقة بوقت الخادم مع عنوان IP وإصدار التطبيق وبصمة النص.
          نشر إصدار جديد يُلزم جميع الأطباء بالموافقة من جديد. ما دام لا يوجد إصدار منشور فلا يُطلب من الأطباء شيء.
        </div>
      </div>

      <div v-if="loading && !versions.length" class="flex justify-center py-10"><ProgressSpinner style="width: 40px; height: 40px" /></div>

      <section v-else class="card">
        <div class="card-head">
          <h3>الإصدار الحالي</h3>
          <span v-if="current" class="badge b-green">الإصدار {{ current.version }}</span>
          <span v-else class="badge b-gray">لا يوجد إصدار منشور</span>
        </div>
        <dl v-if="current" class="kv">
          <dt>العنوان</dt><dd>{{ current.title }}</dd>
          <dt>نُشر</dt><dd>{{ current.publishedAt ? formatRiyadh(current.publishedAt) : '—' }} <span class="faint">(بتوقيت الرياض)</span><span v-if="current.publishedByName" class="muted"> · {{ current.publishedByName }}</span></dd>
          <dt>وافق عليه</dt><dd>{{ acceptanceRate(current.acceptancesCount, dentistsCount) }}</dd>
          <dt>بصمة النص</dt><dd><span class="mono" :title="current.contentSha256 ?? ''">{{ shortHash(current.contentSha256) }}</span></dd>
        </dl>
        <p v-else class="muted text-[13px]">لم تُنشر الاتفاقية بعد، والتطبيق يعمل دون طلب الموافقة. اكتب النص المعتمد في مسودة ثم انشره.</p>
        <div v-if="current" class="mt-3 flex gap-2">
          <Button size="small" severity="secondary" outlined @click="viewing = current"><AppIcon name="eye" :size="15" /> عرض النص</Button>
          <Button size="small" severity="secondary" outlined @click="showAcceptances(current)"><AppIcon name="userCheck" :size="15" /> الموافقات</Button>
        </div>
      </section>

      <section v-if="editing" class="card" aria-label="المسودة">
        <div class="card-head">
          <h3>{{ draft ? `مسودة الإصدار ${draft.version}` : 'مسودة جديدة' }}</h3>
          <span class="badge b-amber">غير منشورة</span>
        </div>
        <form class="grid gap-3" @submit.prevent="save">
          <label class="field"><span>العنوان</span><InputText v-model="form.title" fluid maxlength="200" /></label>
          <div class="flex items-center justify-between">
            <span class="text-[13px] font-semibold">النص</span>
            <SelectButton v-model="preview" :options="[{ label: 'تحرير', value: false }, { label: 'معاينة', value: true }]" option-label="label" option-value="value" :allow-empty="false" size="small" />
          </div>
          <template v-if="!preview">
            <label class="field"><span>النص العربي (يراه الطبيب كما هو، بفقراته)</span><Textarea v-model="form.bodyAr" fluid rows="16" auto-resize dir="rtl" maxlength="60000" /></label>
            <label class="field"><span>النص الإنجليزي (اختياري، يظهر تحت النص العربي)</span><Textarea v-model="form.bodyEn" fluid rows="6" auto-resize dir="ltr" maxlength="60000" /></label>
          </template>
          <div v-else class="rounded-xl border p-4" style="border-color: var(--line); max-height: 32rem; overflow: auto" data-test="nda-preview">
            <span class="badge b-gray">الإصدار {{ draft?.version ?? (versions[0]?.version ?? 0) + 1 }}</span>
            <h4 class="mt-2 mb-3 text-[17px] font-bold">{{ form.title }}</h4>
            <p class="whitespace-pre-wrap leading-8">{{ form.bodyAr }}</p>
            <template v-if="form.bodyEn?.trim()">
              <hr class="my-4" style="border-color: var(--line)">
              <p class="whitespace-pre-wrap leading-7" dir="ltr">{{ form.bodyEn }}</p>
            </template>
            <p class="mt-4 text-[12.5px] muted">في التطبيق: يمرّر الطبيب حتى نهاية النص، ثم يؤشّر «قرأت اتفاقية عدم الإفصاح وأوافق عليها» ويضغط «أوافق».</p>
          </div>
          <p v-if="problem" class="text-[13px]" style="color: var(--red-600)">{{ problem }}</p>
          <div class="flex flex-wrap justify-end gap-2 pt-2">
            <Button type="button" text severity="danger" size="small" @click="discard"><AppIcon name="trash" :size="15" /> {{ draft ? 'حذف المسودة' : 'إلغاء' }}</Button>
            <Button type="submit" severity="secondary" outlined size="small" :loading="saving" :disabled="!!problem">حفظ المسودة</Button>
            <Button type="button" size="small" :loading="publishing" :disabled="!!problem" @click="publish"><AppIcon name="send" :size="15" /> نشر</Button>
          </div>
        </form>
      </section>

      <section class="card !p-0 overflow-hidden">
        <div class="card-head px-4 pt-4"><h3>الإصدارات</h3></div>
        <DataTable :value="versions" :loading="loading" data-key="id">
          <template #empty><div class="py-8 text-center muted">لا توجد إصدارات بعد.</div></template>
          <Column header="الإصدار"><template #body="{ data: v }"><strong>{{ v.version }}</strong></template></Column>
          <Column header="الحالة"><template #body="{ data: v }"><span class="badge" :class="NDA_STATUS[v.status as keyof typeof NDA_STATUS].badge">{{ NDA_STATUS[v.status as keyof typeof NDA_STATUS].label }}</span></template></Column>
          <Column field="title" header="العنوان" />
          <Column header="نُشر (الرياض)"><template #body="{ data: v }">{{ v.publishedAt ? formatRiyadh(v.publishedAt) : '—' }}</template></Column>
          <Column header="الموافقات"><template #body="{ data: v }">{{ v.status === 'draft' ? '—' : v.acceptancesCount }}</template></Column>
          <Column header="" style="width: 12rem">
            <template #body="{ data: v }">
              <div class="flex justify-end gap-1">
                <Button text size="small" severity="secondary" @click="viewing = v">عرض</Button>
                <Button v-if="v.status !== 'draft'" text size="small" severity="secondary" @click="showAcceptances(v)">الموافقات</Button>
              </div>
            </template>
          </Column>
        </DataTable>
      </section>

      <section id="nda-acceptances" class="card !p-0 overflow-hidden">
        <div class="card-head flex-wrap px-4 pt-4">
          <h3>الموافقات</h3>
          <div class="flex flex-wrap items-center gap-2">
            <Select v-model="filterVersion" :options="versionOptions" option-label="label" option-value="value" size="small" aria-label="الإصدار" />
            <InputText v-model="search" size="small" placeholder="اسم الطبيب" aria-label="بحث باسم الطبيب" @keyup.enter="loadAcceptances" />
            <Button size="small" severity="secondary" outlined @click="loadAcceptances"><AppIcon name="search" :size="15" /> بحث</Button>
            <Button size="small" severity="secondary" outlined :disabled="!acceptances.length" @click="exportCsv"><AppIcon name="download" :size="15" /> تصدير CSV</Button>
          </div>
        </div>
        <DataTable :value="acceptances" :loading="acceptancesLoading" data-key="id" paginator :rows="20">
          <template #empty><div class="py-8 text-center muted">لا توجد موافقات مطابقة.</div></template>
          <Column header="الطبيب"><template #body="{ data: a }">{{ a.dentistName ?? a.signerName ?? '—' }}</template></Column>
          <Column header="الإصدار"><template #body="{ data: a }">{{ a.version }}</template></Column>
          <Column header="وقت الموافقة (الرياض)"><template #body="{ data: a }"><span :title="a.acceptedAt">{{ formatRiyadh(a.acceptedAt) }}</span></template></Column>
          <Column header="IP"><template #body="{ data: a }"><span class="mono">{{ a.ip ?? '—' }}</span></template></Column>
          <Column header="إصدار التطبيق"><template #body="{ data: a }"><span class="mono">{{ a.appVersion ?? '—' }}</span></template></Column>
          <Column header="المنصة"><template #body="{ data: a }">{{ platformLabel(a.platform) }}</template></Column>
        </DataTable>
      </section>
    </div>

    <Dialog :visible="!!viewing" modal :header="viewing ? `الإصدار ${viewing.version} — ${viewing.title}` : ''" :style="{ width: '44rem' }" :breakpoints="{ '640px': '95vw' }" @update:visible="(v: boolean) => { if (!v) viewing = null }">
      <template v-if="viewing">
        <p class="mb-3 text-[12.5px] muted">
          {{ NDA_STATUS[viewing.status].label }}<template v-if="viewing.publishedAt"> · نُشر {{ formatRiyadh(viewing.publishedAt) }}</template>
          <template v-if="viewing.contentSha256"> · <span class="mono">{{ shortHash(viewing.contentSha256) }}</span></template>
        </p>
        <p class="whitespace-pre-wrap leading-8">{{ viewing.bodyAr }}</p>
        <template v-if="viewing.bodyEn">
          <hr class="my-4" style="border-color: var(--line)">
          <p class="whitespace-pre-wrap leading-7" dir="ltr">{{ viewing.bodyEn }}</p>
        </template>
      </template>
    </Dialog>
  </div>
</template>
