<script setup lang="ts">
import type { ExtractionMethod, KnowledgeSource, SourceType, SourceVersion } from '~/types/api'

definePageMeta({ layout: 'panel' })
useHead({ title: 'قاعدة المعرفة — DentLegal' })

const api = useApi()
const toast = useToast()
const confirm = useConfirm()

const sources = ref<KnowledgeSource[]>([])
const loading = ref(true)
const uploadOpen = ref(false)
const uploading = ref(false)
const form = reactive<{ sourceId: string | null; newSourceTitle: string; newSourceType: SourceType; edition: string; effectiveFrom: Date | null; fileName: string; extractionMethod: ExtractionMethod }>({
  sourceId: null, newSourceTitle: '', newSourceType: 'regulation', edition: '', effectiveFrom: null, fileName: '', extractionMethod: 'auto',
})
let poll: ReturnType<typeof setInterval> | null = null

// «cards» is how a cards file was read, not a choice: such files are recognised from their content.
const extractionOptions = (Object.keys(EXTRACTION_LABELS) as ExtractionMethod[]).filter((m) => m !== 'cards').map((value) => ({ value, label: EXTRACTION_LABELS[value] }))
const sourceTypeOptions = (Object.keys(SOURCE_TYPE_LABELS) as SourceType[]).map((value) => ({ value, label: SOURCE_TYPE_LABELS[value] }))
const isCardsFile = computed(() => form.fileName.toLowerCase().endsWith('.md'))
const sourceOptions = computed(() => [...sources.value.map((s) => ({ value: s.id, label: s.title })), { value: '__new', label: '+ مصدر جديد' }])

const active = computed(() => sources.value.flatMap((s) => s.versions.filter((v) => v.status === 'active')))
const kpis = computed(() => ({
  sources: active.value.length,
  chunks: active.value.reduce((sum, v) => sum + v.chunkCount, 0),
  archived: sources.value.flatMap((s) => s.versions).filter((v) => v.status === 'archived').length,
  pending: sources.value.flatMap((s) => s.versions).filter((v) => v.status === 'processing' || v.status === 'review').length,
}))

async function load() {
  try {
    sources.value = await api.admin.listSources()
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}

// Poll while something is queued or being indexed so the status and progress update without a reload.
watch(() => sources.value.some((s) => s.versions.some((v) => v.status === 'processing' || v.status === 'uploaded')), (processing) => {
  if (processing && !poll) poll = setInterval(load, 2500)
  if (!processing && poll) { clearInterval(poll); poll = null }
})
onMounted(load)
onBeforeUnmount(() => { if (poll) clearInterval(poll) })

const file = shallowRef<File | null>(null)
function onFile(event: { files: File[] }) {
  file.value = event.files[0] ?? null
  form.fileName = file.value?.name ?? ''
}

const canUpload = computed(() => !!form.fileName && !!form.edition.trim() && (form.sourceId !== '__new' ? !!form.sourceId : !!form.newSourceTitle.trim()))

async function upload() {
  uploading.value = true
  try {
    await api.admin.uploadVersion({
      sourceId: form.sourceId === '__new' ? null : form.sourceId, newSourceTitle: form.newSourceTitle.trim(), newSourceType: form.newSourceType, edition: form.edition.trim(),
      effectiveFrom: form.effectiveFrom ? form.effectiveFrom.toISOString().slice(0, 10) : null, fileName: form.fileName, extractionMethod: form.extractionMethod, file: file.value,
    })
    file.value = null
    uploadOpen.value = false
    Object.assign(form, { sourceId: null, newSourceTitle: '', newSourceType: 'regulation', edition: '', effectiveFrom: null, fileName: '', extractionMethod: 'auto' })
    toast.add({ severity: 'info', summary: 'بدأت الفهرسة', detail: 'سيظهر الإصدار «بانتظار النشر» عند اكتمالها لتراجعه قبل النشر.', life: 4000 })
    await load()
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    uploading.value = false
  }
}

// The stored reason is `code: details`; the code gets a plain explanation, the details stay as they are.
const FAILURE_REASONS: Record<string, string> = {
  invalid_cards: 'الملف لا يطابق صيغة البطاقات. صحّح المواضع المذكورة ثم ارفعه إصدارًا جديدًا.',
  unsupported_media_type: 'نوع الملف غير مدعوم: PDF أو ملف بطاقات dentlegal-cards/1 فقط.',
  no_content: 'لم يُعثر على نص في الملف.',
  file_too_large: 'الملف أكبر من الحد المسموح.',
  ai_unavailable: 'خدمة الذكاء الاصطناعي غير متاحة الآن. أعد الفهرسة بعد قليل.',
  batch_timeout: 'لم تكتمل دفعة النسخ الآلي في الوقت المحدد. أعد الفهرسة.',
  internal_error: 'خطأ داخلي في خدمة الفهرسة. أعد المحاولة، وإن تكرر أرسل التفاصيل للدعم الفني.',
}
function failureReason(error: string): string {
  return FAILURE_REASONS[error.split(':', 1)[0]!.trim()] ?? 'فشلت الفهرسة.'
}

function publish(source: KnowledgeSource, version: SourceVersion) {
  confirm.require({
    header: 'نشر الإصدار',
    message: `سيصبح «${version.edition}» الإصدار الساري من «${source.title}»، ويُؤرشف الإصدار السابق. الردود القديمة تحتفظ بمصادرها.`,
    acceptProps: { label: 'نشر' },
    rejectProps: { label: 'إلغاء', severity: 'secondary', outlined: true },
    accept: async () => {
      try { await api.admin.publishVersion(version.id); await load(); toast.add({ severity: 'success', summary: 'نُشر الإصدار', life: 2500 }) } catch (e) { toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 }) }
    },
  })
}

async function reindex(version: SourceVersion) {
  try { await api.admin.reindexVersion(version.id); await load() } catch (e) { toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 }) }
}

// Indexing progress. Stages run in order, so the bar fills across them: reading pages is most of a PDF's time,
// embeddings most of a cards file's (which has no pages to read). `null` percent = no measure yet (indeterminate).
function indexing(version: SourceVersion): { percent: number | null; label: string } {
  const p = version.progress
  const cardsFile = version.fileName.toLowerCase().endsWith('.md')
  if (version.status === 'uploaded') return { percent: null, label: 'في الانتظار…' }
  if (!p) return { percent: null, label: 'بدء الفهرسة…' }
  const share = (done: number, total: number) => (total > 0 ? Math.min(1, done / total) : 0)
  const [readEnd, embedEnd] = cardsFile ? [0, 95] : [75, 97]
  switch (p.stage) {
    case 'pages':
      return { percent: Math.round(readEnd * share(p.done, p.total)), label: `قراءة الصفحات: ${p.done} من ${p.total}` }
    case 'batch':
      return { percent: null, label: p.total ? `بانتظار النسخ الآلي لـ ${p.total} صفحة (عادةً خلال ساعة)` : 'بانتظار النسخ الآلي (عادةً خلال ساعة)' }
    case 'embedding':
      return { percent: Math.round(readEnd + (embedEnd - readEnd) * share(p.done, p.total)), label: `تجهيز المقاطع للبحث: ${p.done} من ${p.total}` }
    default:
      return { percent: embedEnd + 2, label: `حفظ ${p.total} مقطعًا…` }
  }
}

// Never-published versions only (a failed upload, a mistaken file): published ones are cited by earlier answers.
function canDelete(version: SourceVersion): boolean {
  return !version.publishedAt && version.status !== 'active' && version.status !== 'processing'
}

function remove(source: KnowledgeSource, version: SourceVersion) {
  const last = source.versions.length === 1
  confirm.require({
    header: 'حذف الإصدار',
    message: `سيُحذف «${version.edition}» نهائيًا مع ملفه ومقاطعه${last ? `، ويُحذف المصدر «${source.title}» لأنه لا يحوي إصدارًا آخر` : ''}. لا يمكن التراجع.`,
    acceptProps: { label: 'حذف', severity: 'danger' },
    rejectProps: { label: 'إلغاء', severity: 'secondary', outlined: true },
    accept: async () => {
      try { await api.admin.deleteVersion(version.id); await load(); toast.add({ severity: 'success', summary: 'حُذف الإصدار', life: 2500 }) } catch (e) { toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 }) }
    },
  })
}

async function archive(version: SourceVersion) {
  try { await api.admin.archiveVersion(version.id); await load() } catch (e) { toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 }) }
}
</script>

<template>
  <div>
    <PanelTopbar title="قاعدة المعرفة" crumb="لوحة الإدارة / المحتوى">
      <template #actions>
        <MockDataBadge />
        <Button size="small" @click="uploadOpen = true"><AppIcon name="upload" :size="16" /> رفع إصدار جديد</Button>
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div class="grid gap-3.5 sm:grid-cols-2 xl:grid-cols-4">
        <KpiCard icon="book" :value="kpis.sources" label="مصادر سارية" />
        <KpiCard icon="layers" :value="kpis.chunks" label="مقطعًا مفهرسًا (حسب المادة والفقرة)" />
        <KpiCard icon="history" :value="kpis.archived" label="إصدار مؤرشف محفوظ" />
        <KpiCard icon="refresh" :value="kpis.pending" label="بانتظار الفهرسة أو النشر" />
      </div>

      <div v-if="loading" class="flex justify-center py-10"><ProgressSpinner style="width: 36px; height: 36px" /></div>
      <section v-for="source in sources" :key="source.id" class="card !p-0 overflow-hidden">
        <div class="flex flex-wrap items-center gap-2 border-b border-line px-4 py-3">
          <AppIcon name="book" /><h3 class="m-0 text-[15px] font-bold">{{ source.title }}</h3>
          <span class="mono muted">{{ source.code }}</span>
        </div>
        <DataTable :value="source.versions" data-key="id">
          <Column header="الإصدار"><template #body="{ data }"><bdi class="font-bold">{{ data.versionLabel }}</bdi> · <bdi>{{ data.edition }}</bdi></template></Column>
          <Column header="الحالة"><template #body="{ data }">
            <span class="badge" :class="VERSION_STATUS[data.status as SourceVersion['status']].cls">{{ VERSION_STATUS[data.status as SourceVersion['status']].label }}</span>
            <div v-if="data.status === 'processing' || data.status === 'uploaded'" class="mt-1.5 w-[260px] max-w-full">
              <ProgressBar :value="indexing(data).percent ?? undefined" :mode="indexing(data).percent === null ? 'indeterminate' : 'determinate'" :show-value="false" style="height: 6px" />
              <div class="muted mt-1 flex justify-between gap-2 text-[12px]">
                <span>{{ indexing(data).label }}</span>
                <span v-if="indexing(data).percent !== null" class="tabular-nums">{{ indexing(data).percent }}٪</span>
              </div>
            </div>
            <div v-if="data.status === 'failed' && data.error" class="mt-1.5 max-w-[420px] text-[12px] leading-5">
              <div class="font-semibold text-red-700">{{ failureReason(data.error) }}</div>
              <div class="muted whitespace-pre-line" dir="auto">{{ data.error }}</div>
            </div>
          </template></Column>
          <Column header="المقاطع" class="col-num"><template #body="{ data }">{{ data.chunkCount || '—' }}</template></Column>
          <Column header="طريقة الاستخراج"><template #body="{ data }">{{ EXTRACTION_LABELS[data.extractionMethod as ExtractionMethod] }}</template></Column>
          <Column header="الملف"><template #body="{ data }"><bdi class="text-xs muted">{{ data.fileName }}</bdi></template></Column>
          <Column header="آخر تحديث"><template #body="{ data }"><DualDate :value="data.updatedAt" /></template></Column>
          <Column header="" class="w-px whitespace-nowrap">
            <template #body="{ data }">
              <div class="flex gap-1">
                <Button size="small" text label="معاينة المقاطع" :disabled="data.status === 'processing' || !data.chunkCount" @click="navigateTo(`/admin/knowledge/${data.id}`)" />
                <Button v-if="data.status === 'review'" size="small" label="نشر الإصدار" @click="publish(source, data)" />
                <Button v-if="data.status === 'review' || data.status === 'failed'" size="small" text severity="secondary" label="إعادة الفهرسة" @click="reindex(data)" />
                <Button v-if="data.status === 'review'" size="small" text severity="danger" label="أرشفة" @click="archive(data)" />
                <Button v-if="canDelete(data)" size="small" text severity="danger" label="حذف" @click="remove(source, data)" />
              </div>
            </template>
          </Column>
        </DataTable>
      </section>

      <div class="alert teal"><AppIcon name="info" /><div>يستخدم المحرك الإصدار الساري فقط. كل إصدار جديد يُفهرس ثم ينتظر مراجعتك قبل النشر، وتبقى الإصدارات السابقة محفوظة للمرجعية.</div></div>
    </div>

    <Dialog v-model:visible="uploadOpen" modal header="رفع إصدار جديد" :style="{ width: '520px' }">
      <div class="flex flex-col gap-3">
        <div class="flex flex-col gap-1.5"><label class="text-[13px] font-semibold" for="k-src">المصدر</label>
          <Select v-model="form.sourceId" input-id="k-src" :options="sourceOptions" option-label="label" option-value="value" placeholder="اختر المصدر" /></div>
        <div v-if="form.sourceId === '__new'" class="grid grid-cols-2 gap-3">
          <div class="flex flex-col gap-1.5"><label class="text-[13px] font-semibold" for="k-new">اسم المصدر الجديد</label><InputText id="k-new" v-model="form.newSourceTitle" /></div>
          <div class="flex flex-col gap-1.5"><label class="text-[13px] font-semibold" for="k-type">نوع المصدر</label>
            <Select v-model="form.newSourceType" input-id="k-type" :options="sourceTypeOptions" option-label="label" option-value="value" /></div>
        </div>
        <div class="grid grid-cols-2 gap-3">
          <div class="flex flex-col gap-1.5"><label class="text-[13px] font-semibold" for="k-ed">الإصدار</label><InputText id="k-ed" v-model="form.edition" placeholder="مثال: الإصدار الرابع 1447هـ" /></div>
          <div class="flex flex-col gap-1.5"><label class="text-[13px] font-semibold" for="k-date">تاريخ السريان</label><DatePicker v-model="form.effectiveFrom" input-id="k-date" date-format="yy-mm-dd" show-icon /></div>
        </div>
        <div v-if="!isCardsFile" class="flex flex-col gap-1.5"><label class="text-[13px] font-semibold" for="k-method">طريقة الاستخراج</label>
          <Select v-model="form.extractionMethod" input-id="k-method" :options="extractionOptions" option-label="label" option-value="value" />
          <small class="muted">«تلقائي» يقرأ طبقة النص في الملف، ويتحوّل إلى OCR إن كانت تالفة.</small></div>
        <div class="flex flex-col gap-1.5"><span class="text-[13px] font-semibold">الملف (PDF، أو ملف بطاقات معرفة .md)</span>
          <FileUpload mode="basic" accept=".pdf,.md" :max-file-size="50_000_000" choose-label="اختيار ملف" :auto="false" custom-upload @select="onFile" />
          <small v-if="form.fileName" class="muted">{{ form.fileName }}</small>
          <small v-if="isCardsFile" class="muted">ملف بطاقات: يُقسَّم بطاقةً بطاقة كما أُعدّ، دون استخراج نص. افحصه قبل الرفع (docs/ingestion/knowledge-cards.md).</small></div>
      </div>
      <template #footer>
        <Button severity="secondary" text label="إلغاء" @click="uploadOpen = false" />
        <Button label="رفع وبدء الفهرسة" :loading="uploading" :disabled="!canUpload" @click="upload" />
      </template>
    </Dialog>
  </div>
</template>
