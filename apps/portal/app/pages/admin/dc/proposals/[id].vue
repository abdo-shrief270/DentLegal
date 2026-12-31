<script setup lang="ts">
import type { DcContentProblem, DcProposalDetail, DcProposalItem, DcSectionType, DcTemplateDetail } from '~/types/dc'
import { ApiError } from '~/types/client'

definePageMeta({ layout: 'panel' })

// One proposal (docs/dental-consent-api.md §10): each changed block with the template's text and the doctor's, in
// Arabic and English, as an inline word diff or one above the other. Accept creates a new draft version with the
// proposed text (nothing is published) and reports the content problems the draft now has; reject asks for a note.
const route = useRoute()
const api = useApi()
const toast = useToast()

const proposal = ref<DcProposalDetail | null>(null)
const template = ref<DcTemplateDetail | null>(null)
const loading = ref(true)
const view = ref<'diff' | 'both'>('diff')
const viewOptions = [{ value: 'diff', label: 'الفرق' }, { value: 'both', label: 'الأصلي والمقترح' }]
/** The draft the last accept created on this page, and the library content errors it has. */
const created = ref<{ id: string; problems: DcContentProblem[] } | null>(null)

useHead(() => ({ title: proposal.value ? `اقتراح على ${proposal.value.template.titleAr} — DentLegal` : 'اقتراح طبيب' }))

const pending = computed(() => proposal.value?.status === 'pending')
const openDraft = computed(() => template.value?.versions.find((v) => v.status === 'draft') ?? null)
const resultVersionNo = computed(() => template.value?.versions.find((v) => v.id === proposal.value?.resultVersionId)?.versionNo ?? null)
/** Back to the list the proposal was in when opened (deciding it here returns to the queue). */
const backTo = ref('/admin/dc/proposals')

/** Items grouped by block, in the order they came; a language the doctor didn't change has no item. */
interface Block { key: string; ordinal: number; sectionType: DcSectionType; ar: DcProposalItem | null; en: DcProposalItem | null }
const blocks = computed<Block[]>(() => {
  const out: Block[] = []
  for (const item of proposal.value?.items ?? []) {
    let b = out.find((x) => x.key === item.blockKey)
    if (!b) out.push(b = { key: item.blockKey, ordinal: item.sectionOrdinal, sectionType: item.sectionType, ar: null, en: null })
    b[item.lang] = item
  }
  return out
})

async function loadTemplate(id: string) {
  // The template's open draft, if any, is what makes an accept fail; it is only a hint, so a failure here is ignored.
  template.value = await api.dc.getTemplate(id).catch(() => template.value)
}
async function load() {
  loading.value = true
  try {
    proposal.value = await api.dc.getProposal(String(route.params.id))
    if (proposal.value.status !== 'pending') backTo.value = `/admin/dc/proposals?status=${proposal.value.status}`
    await loadTemplate(proposal.value.template.id)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
onMounted(load)

const LANG = { ar: 'العربية', en: 'الإنجليزية' } as const
const stats = (item: DcProposalItem) => diffStats(item.diff ?? wordDiff(item.originalText, item.proposedText))
/** `sections.{i}.body_{lang}` → «القسم 3 — النص العربي». */
function problemPlace(field: string) {
  const m = /^sections\.(\d+)\.body_(ar|en)$/.exec(field)
  return m ? `القسم ${Number(m[1]) + 1} — النص ${m[2] === 'ar' ? 'العربي' : 'الإنجليزي'}` : field
}

// ---------- decisions ----------
const acceptOpen = ref(false)
const rejectOpen = ref(false)
const note = ref('')
const busy = ref(false)
const attempted = ref(false)
/** Why the last accept was refused: a draft in the way (409 `version_draft_exists`) or sections that moved (`proposal_outdated`). */
const refused = ref<{ code: string; message: string; versionId: string | null; blockKey: string | null } | null>(null)

function openAccept() { note.value = ''; refused.value = null; acceptOpen.value = true }
function openReject() { note.value = ''; attempted.value = false; rejectOpen.value = true }

async function accept() {
  if (!proposal.value) return
  busy.value = true
  refused.value = null
  try {
    const res = await api.dc.acceptProposal(proposal.value.id, note.value.trim() || null)
    proposal.value = res.proposal
    created.value = { id: res.proposal.resultVersionId ?? '', problems: res.contentProblems }
    acceptOpen.value = false
    toast.add({ severity: 'success', summary: 'قُبل الاقتراح', detail: 'أُنشئت مسودة جديدة بالنص المقترح. راجعها ثم انشرها.', life: 4000 })
    await loadTemplate(res.proposal.template.id)
  } catch (e) {
    if (e instanceof ApiError && (e.code === 'version_draft_exists' || e.code === 'proposal_outdated')) {
      const id = e.details.version_id
      const key = e.details.block_key
      refused.value = { code: e.code, message: e.message, versionId: typeof id === 'string' ? id : openDraft.value?.id ?? null, blockKey: typeof key === 'string' ? key : null }
    } else {
      toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
      // Decided elsewhere in the meantime: show what was decided.
      if (e instanceof ApiError && e.code === 'proposal_not_pending') { acceptOpen.value = false; await load() }
    }
  } finally {
    busy.value = false
  }
}

async function reject() {
  if (!proposal.value) return
  attempted.value = true
  if (!note.value.trim()) return
  busy.value = true
  try {
    proposal.value = await api.dc.rejectProposal(proposal.value.id, note.value.trim())
    rejectOpen.value = false
    toast.add({ severity: 'success', summary: 'رُفض الاقتراح', life: 3000 })
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
    if (e instanceof ApiError && e.code === 'proposal_not_pending') { rejectOpen.value = false; await load() }
  } finally {
    busy.value = false
  }
}

const versionLink = (id: string) => `/admin/dc/templates/versions/${id}`
</script>

<template>
  <div>
    <PanelTopbar :title="proposal ? `اقتراح على ${proposal.template.titleAr}` : 'اقتراح طبيب'" crumb="لوحة الإدارة / الإقرارات / اقتراحات الأطباء">
      <template #actions>
        <MockDataBadge />
        <span v-if="proposal" class="badge" :class="DC_PROPOSAL_STATUS[proposal.status].cls">{{ DC_PROPOSAL_STATUS[proposal.status].label }}</span>
        <Button size="small" severity="secondary" outlined @click="navigateTo(backTo)"><AppIcon name="chevR" :size="15" /> الاقتراحات</Button>
        <template v-if="proposal && pending">
          <Button size="small" severity="danger" outlined @click="openReject"><AppIcon name="x" :size="16" /> رفض</Button>
          <Button size="small" @click="openAccept"><AppIcon name="check" :size="16" /> قبول</Button>
        </template>
      </template>
    </PanelTopbar>

    <div v-if="loading" class="flex justify-center py-16"><ProgressSpinner style="width: 36px; height: 36px" /></div>
    <div v-else-if="proposal" class="flex flex-col gap-4 p-6">
      <div v-if="proposal.status === 'accepted'" class="alert green" role="status">
        <AppIcon name="checkCircle" class="mt-1 shrink-0" />
        <div class="grow">
          <template v-if="created">قُبل الاقتراح وأُنشئت <b>{{ resultVersionNo ? `مسودة الإصدار ${resultVersionNo}` : 'مسودة جديدة' }}</b> بالنص المقترح. لم يُنشر شيء: راجع المسودة ثم انشرها بالمراجعَين.</template>
          <template v-else>قُبل الاقتراح وأُدرج نصه في {{ resultVersionNo ? `الإصدار ${resultVersionNo}` : 'إصدار جديد' }} من القالب.</template>
        </div>
        <NuxtLink v-if="proposal.resultVersionId" :to="versionLink(proposal.resultVersionId)" class="link shrink-0 font-semibold">
          {{ created ? 'فتح المسودة' : 'فتح الإصدار' }}
        </NuxtLink>
      </div>
      <div v-if="created?.problems.length" class="alert amber" role="status" aria-label="مشكلات المحتوى في المسودة">
        <AppIcon name="alert" class="mt-1 shrink-0" />
        <div class="grow">
          <div class="font-semibold">في المسودة الجديدة {{ created.problems.length === 1 ? 'مشكلة محتوى' : `${created.problems.length} مشكلات محتوى` }} تُصلح في المحرر قبل النشر:</div>
          <ul class="m-0 mt-1 ps-5">
            <li v-for="(p, i) in created.problems" :key="i"><span class="font-semibold">{{ problemPlace(p.field) }}:</span> {{ p.message }}</li>
          </ul>
        </div>
      </div>
      <div v-if="proposal.status === 'rejected'" class="alert red" role="status">
        <AppIcon name="x" class="mt-1 shrink-0" /><div>رُفض الاقتراح، ويبقى القالب كما هو.</div>
      </div>
      <div v-else-if="pending && openDraft" class="alert amber">
        <AppIcon name="info" class="mt-1 shrink-0" />
        <div class="grow">لهذا القالب مسودة مفتوحة (الإصدار {{ openDraft.versionNo }}). لا يُقبل الاقتراح حتى تُنشر، لأن القبول يُنشئ مسودة جديدة.</div>
        <NuxtLink :to="versionLink(openDraft.id)" class="link shrink-0 font-semibold">فتح المسودة</NuxtLink>
      </div>

      <div class="grid gap-4 xl:grid-cols-[minmax(0,1fr)_380px]">
        <section class="card flex flex-col gap-2">
          <div class="card-head"><h3>ملاحظة الطبيب</h3></div>
          <p v-if="proposal.note" class="m-0 text-[14px] leading-8">{{ proposal.note }}</p>
          <p v-else class="m-0 faint">لم يكتب الطبيب ملاحظة.</p>
          <template v-if="proposal.status !== 'pending'">
            <div class="mt-3 border-t border-line pt-3 card-head"><h3>القرار</h3>
              <span v-if="proposal.decidedAt" class="text-xs muted"><DualDate :value="proposal.decidedAt" inline /><template v-if="proposal.decidedBy"> · {{ proposal.decidedBy.name }}</template></span>
            </div>
            <p v-if="proposal.decisionNote" class="m-0 text-[14px] leading-8">{{ proposal.decisionNote }}</p>
            <p v-else class="m-0 faint">بلا ملاحظة.</p>
          </template>
        </section>
        <section class="card text-[13px] leading-8">
          <div><span class="muted">القالب:</span> <NuxtLink :to="`/admin/dc/templates/${proposal.template.id}`" class="link">{{ proposal.template.titleAr }}</NuxtLink> <span class="mono whitespace-nowrap">({{ proposal.template.code }})</span></div>
          <div v-if="proposal.baseVersion"><span class="muted">الإصدار الأصل:</span> <NuxtLink :to="versionLink(proposal.baseVersion.id)" class="link num">v{{ proposal.baseVersion.versionNo }}</NuxtLink></div>
          <div><span class="muted">الطبيب:</span> {{ proposal.doctor.name }}</div>
          <div><span class="muted">أُرسل:</span> <DualDate :value="proposal.submittedAt" with-time inline /></div>
          <div><span class="muted">الأقسام:</span> <span class="num">{{ blocks.length }}</span> <span class="muted">· التعديلات:</span> <span class="num">{{ proposal.itemsCount }}</span></div>
        </section>
      </div>

      <div class="flex flex-wrap items-center gap-3">
        <h2 class="m-0 text-[16px] font-bold">الأقسام المقترحة</h2>
        <span class="grow" />
        <SelectButton v-model="view" :options="viewOptions" option-label="label" option-value="value" :allow-empty="false" size="small" aria-label="طريقة العرض" />
      </div>

      <section v-for="b in blocks" :key="b.key" class="card flex flex-col gap-3" :aria-label="`القسم ${b.key}`">
        <div class="flex flex-wrap items-center gap-2">
          <h3 class="m-0 text-[15px] font-bold">{{ DC_SECTION_TYPE_LABELS[b.sectionType] ?? b.sectionType }}</h3>
          <span class="mono faint">{{ b.key }}</span>
          <span class="badge b-gray">القسم <span class="num">{{ b.ordinal }}</span> في القالب</span>
        </div>
        <div class="grid gap-3 lg:grid-cols-2">
          <div v-for="lang in (['ar', 'en'] as const)" :key="lang" class="pane">
            <div class="pane-h">
              <span>{{ LANG[lang] }}</span>
              <span v-if="b[lang] && view === 'diff'" class="flex gap-2 text-[12px] font-semibold">
                <span class="num text-[var(--green-600)]">+{{ stats(b[lang]!).inserted }}</span>
                <span class="num text-[var(--red-600)]">−{{ stats(b[lang]!).deleted }}</span>
              </span>
            </div>
            <div class="pane-b">
              <p v-if="!b[lang]" class="m-0 faint">لم يغيّر الطبيب النص {{ lang === 'ar' ? 'العربي' : 'الإنجليزي' }}، ويبقى كما في القالب.</p>
              <DcDiffText v-else-if="view === 'diff'" :before="b[lang]!.originalText" :after="b[lang]!.proposedText" :ops="b[lang]!.diff" :lang="lang" />
              <div v-else class="flex flex-col gap-3">
                <div>
                  <div class="mb-1 text-[12px] font-semibold muted">النص الأصلي</div>
                  <div class="plain" :dir="lang === 'ar' ? 'rtl' : 'ltr'" :lang="lang">{{ b[lang]!.originalText }}</div>
                </div>
                <div>
                  <div class="mb-1 text-[12px] font-semibold muted">النص المقترح</div>
                  <div class="plain proposed" :dir="lang === 'ar' ? 'rtl' : 'ltr'" :lang="lang">
                    <template v-if="b[lang]!.proposedText">{{ b[lang]!.proposedText }}</template>
                    <span v-else class="faint">{{ lang === 'ar' ? 'يُحذف النص.' : 'The text is removed.' }}</span>
                  </div>
                </div>
              </div>
            </div>
          </div>
        </div>
      </section>
    </div>

    <Dialog v-model:visible="acceptOpen" modal header="قبول الاقتراح" :style="{ width: '34rem' }" :breakpoints="{ '640px': '95vw' }">
      <form v-if="proposal" class="grid gap-3" novalidate @submit.prevent="accept">
        <p class="m-0 text-[13.5px] leading-7">يُنشأ إصدار مسودة جديد من «{{ proposal.template.titleAr }}» منسوخًا من أحدث إصدار، وفيه النص المقترح ({{ blocks.length }} {{ blocks.length === 1 ? 'قسم' : 'أقسام' }}). لا يُنشر شيء: تُراجع المسودة وتُنشر بالمراجعَين من محرر الإصدار.</p>
        <div class="field"><label for="dc-prop-accept-note">ملاحظة للطبيب (اختياري)</label>
          <Textarea id="dc-prop-accept-note" v-model="note" rows="3" auto-resize maxlength="500" fluid /></div>
        <div v-if="refused?.code === 'version_draft_exists'" class="alert amber" role="alert">
          <AppIcon name="info" class="mt-1 shrink-0" />
          <div class="grow">{{ refused.message }} انشر المسودة الحالية أولًا، أو انقل التعديل إليها يدويًا، ثم أعد المحاولة.</div>
          <NuxtLink v-if="refused.versionId" :to="versionLink(refused.versionId)" class="link shrink-0 font-semibold">فتح المسودة الحالية</NuxtLink>
        </div>
        <div v-else-if="refused" class="alert red" role="alert">
          <AppIcon name="alert" class="mt-1 shrink-0" />
          <div class="grow">{{ refused.message }}<template v-if="refused.blockKey"> (القسم <span class="mono">{{ refused.blockKey }}</span>)</template> لم تُنشأ مسودة.</div>
          <NuxtLink :to="`/admin/dc/templates/${proposal.template.id}`" class="link shrink-0 font-semibold">فتح القالب</NuxtLink>
        </div>
        <div class="flex justify-end gap-2 pt-1">
          <Button type="button" severity="secondary" outlined label="إلغاء" @click="acceptOpen = false" />
          <Button type="submit" label="قبول وإنشاء مسودة" :loading="busy" />
        </div>
      </form>
    </Dialog>

    <Dialog v-model:visible="rejectOpen" modal header="رفض الاقتراح" :style="{ width: '34rem' }" :breakpoints="{ '640px': '95vw' }">
      <form class="grid gap-3" novalidate @submit.prevent="reject">
        <p class="m-0 text-[13.5px] leading-7">يبقى القالب كما هو، ويرى الطبيب سبب الرفض.</p>
        <div class="field"><label for="dc-prop-reject-note">سبب الرفض</label>
          <Textarea id="dc-prop-reject-note" v-model="note" rows="3" auto-resize maxlength="500" fluid :invalid="attempted && !note.trim()" />
          <small v-if="attempted && !note.trim()" class="danger">اكتب سبب الرفض.</small></div>
        <div class="flex justify-end gap-2 pt-1">
          <Button type="button" severity="secondary" outlined label="إلغاء" @click="rejectOpen = false" />
          <Button type="submit" severity="danger" label="رفض الاقتراح" :loading="busy" />
        </div>
      </form>
    </Dialog>
  </div>
</template>

<style scoped>
.field { display: grid; gap: 6px; }
.field > label { font-size: 13px; font-weight: 600; }
.plain { white-space: pre-wrap; font-size: 13.5px; line-height: 2; color: #1c2b31; overflow-wrap: anywhere; padding: 8px 10px; border-radius: 10px; background: var(--bg); }
.plain.proposed { background: var(--teal-50); }
</style>
