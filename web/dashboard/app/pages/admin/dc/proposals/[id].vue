<script setup lang="ts">
import type { DcProposalBlock, DcProposalDetail, DcTemplateDetail } from '~/types/dc'
import { ApiError } from '~/types/client'

definePageMeta({ layout: 'panel' })

// One proposal (docs/dental-consent-api.md §10): each proposed block with the template's text and the doctor's, as an
// inline word diff or side by side. Accept creates a new draft version with the proposed text (nothing is published);
// reject needs a note for the doctor.
const route = useRoute()
const api = useApi()
const toast = useToast()

const proposal = ref<DcProposalDetail | null>(null)
const template = ref<DcTemplateDetail | null>(null)
const loading = ref(true)
const view = ref<'diff' | 'both'>('diff')
const viewOptions = [{ value: 'diff', label: 'الفرق' }, { value: 'both', label: 'الأصلي والمقترح' }]
/** The draft the last accept created, with its number. */
const created = ref<{ id: string; versionNo: number } | null>(null)

useHead(() => ({ title: proposal.value ? `اقتراح على ${proposal.value.template.titleAr} — DentLegal` : 'اقتراح طبيب' }))

const pending = computed(() => proposal.value?.status === 'pending')
const openDraft = computed(() => template.value?.versions.find((v) => v.status === 'draft') ?? null)
/** Back to the list the proposal was in when opened (deciding it here returns to the queue). */
const backTo = ref('/admin/dc/proposals')

async function load() {
  loading.value = true
  try {
    proposal.value = await api.dc.getProposal(String(route.params.id))
    if (proposal.value.status !== 'pending') backTo.value = `/admin/dc/proposals?status=${proposal.value.status}`
    // The template's open draft, if any, is what makes an accept fail; it is only a hint, so a failure here is ignored.
    template.value = await api.dc.getTemplate(proposal.value.template.id).catch(() => null)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
onMounted(load)

const stats = (b: DcProposalBlock, lang: 'ar' | 'en') =>
  diffStats(wordDiff(lang === 'ar' ? b.originalAr : b.originalEn, lang === 'ar' ? b.proposedAr : b.proposedEn))
const blockTitle = (b: DcProposalBlock) => (b.sectionType ? DC_SECTION_TYPE_LABELS[b.sectionType] : 'قسم')

// ---------- decisions ----------
const acceptOpen = ref(false)
const rejectOpen = ref(false)
const note = ref('')
const busy = ref(false)
const attempted = ref(false)
/** 409 `version_draft_exists` from the last accept: the draft that is in the way. */
const draftExists = ref<{ message: string; versionId: string | null } | null>(null)

function openAccept() { note.value = ''; draftExists.value = null; acceptOpen.value = true }
function openReject() { note.value = ''; attempted.value = false; rejectOpen.value = true }

async function accept() {
  if (!proposal.value) return
  busy.value = true
  draftExists.value = null
  try {
    const res = await api.dc.acceptProposal(proposal.value.id, note.value.trim() || null)
    proposal.value = res.proposal
    created.value = { id: res.version.id, versionNo: res.version.versionNo }
    acceptOpen.value = false
    toast.add({ severity: 'success', summary: 'قُبل الاقتراح', detail: `أُنشئت مسودة الإصدار ${res.version.versionNo}. راجعها ثم انشرها.`, life: 4000 })
    template.value = await api.dc.getTemplate(res.proposal.template.id).catch(() => template.value)
  } catch (e) {
    if (e instanceof ApiError && e.code === 'version_draft_exists') {
      const id = e.details.version_id ?? e.details.versionId
      draftExists.value = { message: e.message, versionId: typeof id === 'string' ? id : openDraft.value?.id ?? null }
    } else {
      toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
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
          <template v-if="created">قُبل الاقتراح وأُنشئت <b>مسودة الإصدار {{ created.versionNo }}</b> بالنص المقترح. لم يُنشر شيء: راجع المسودة ثم انشرها بالمراجعَين.</template>
          <template v-else>قُبل الاقتراح وأُدرج نصه في إصدار جديد من القالب.</template>
        </div>
        <NuxtLink v-if="created || proposal.resultVersionId" :to="versionLink(created?.id ?? proposal.resultVersionId!)" class="link shrink-0 font-semibold">
          {{ created ? 'فتح المسودة' : 'فتح الإصدار' }}
        </NuxtLink>
      </div>
      <div v-else-if="proposal.status === 'rejected'" class="alert red" role="status">
        <AppIcon name="x" class="mt-1 shrink-0" /><div>رُفض الاقتراح، ويبقى القالب كما هو.</div>
      </div>
      <div v-else-if="openDraft" class="alert amber">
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
          <div><span class="muted">القالب:</span> <NuxtLink :to="`/admin/dc/templates/${proposal.template.id}`" class="link">{{ proposal.template.titleAr }}</NuxtLink> <span class="mono">({{ proposal.template.code }})</span></div>
          <div v-if="proposal.baseVersion"><span class="muted">الإصدار الأصل:</span> <NuxtLink :to="versionLink(proposal.baseVersion.id)" class="link num">v{{ proposal.baseVersion.versionNo }}</NuxtLink></div>
          <div><span class="muted">رقم الإقرار:</span> <span v-if="proposal.consent" class="mono">{{ proposal.consent.number }}</span><span v-else class="faint">—</span></div>
          <div><span class="muted">الطبيب:</span> {{ proposal.doctor.name }}</div>
          <div v-if="proposal.clinic"><span class="muted">العيادة:</span> {{ proposal.clinic.name }}</div>
          <div><span class="muted">أُرسل:</span> <DualDate :value="proposal.submittedAt" with-time inline /></div>
          <div><span class="muted">الأقسام المقترحة:</span> <span class="num">{{ proposal.blocksCount }}</span></div>
        </section>
      </div>

      <div class="flex flex-wrap items-center gap-3">
        <h2 class="m-0 text-[16px] font-bold">الأقسام المقترحة</h2>
        <span class="grow" />
        <SelectButton v-model="view" :options="viewOptions" option-label="label" option-value="value" :allow-empty="false" size="small" aria-label="طريقة العرض" />
      </div>

      <section v-for="b in proposal.blocks" :key="b.key" class="card flex flex-col gap-3" :aria-label="`القسم ${b.key}`">
        <div class="flex flex-wrap items-center gap-2">
          <h3 class="m-0 text-[15px] font-bold">{{ blockTitle(b) }}</h3>
          <span class="mono faint">{{ b.key }}</span>
          <span class="badge" :class="DC_PROPOSAL_CHANGE[b.change].cls">{{ DC_PROPOSAL_CHANGE[b.change].label }}</span>
          <span v-if="b.editPolicy" class="badge b-gray" :title="DC_EDIT_POLICY_LABELS[b.editPolicy].hint">{{ DC_EDIT_POLICY_LABELS[b.editPolicy].label }}</span>
        </div>
        <div v-if="b.reason" class="text-[13px]"><span class="muted">سبب الطبيب:</span> {{ b.reason }}</div>
        <div class="grid gap-3 lg:grid-cols-2">
          <div v-for="lang in (['ar', 'en'] as const)" :key="lang" class="pane">
            <div class="pane-h">
              <span>{{ lang === 'ar' ? 'العربية' : 'الإنجليزية' }}</span>
              <span v-if="view === 'diff'" class="flex gap-2 text-[12px] font-semibold">
                <span class="num text-[var(--green-600)]">+{{ stats(b, lang).inserted }}</span>
                <span class="num text-[var(--red-600)]">−{{ stats(b, lang).deleted }}</span>
              </span>
            </div>
            <div class="pane-b">
              <DcDiffText v-if="view === 'diff'" :before="lang === 'ar' ? b.originalAr : b.originalEn" :after="lang === 'ar' ? b.proposedAr : b.proposedEn" :lang="lang" />
              <div v-else class="flex flex-col gap-3">
                <div>
                  <div class="mb-1 text-[12px] font-semibold muted">النص الأصلي</div>
                  <div class="plain" :dir="lang === 'ar' ? 'rtl' : 'ltr'" :lang="lang">
                    <template v-if="lang === 'ar' ? b.originalAr : b.originalEn">{{ lang === 'ar' ? b.originalAr : b.originalEn }}</template>
                    <span v-else class="faint">{{ lang === 'ar' ? 'قسم جديد: لا يوجد نص أصلي.' : 'New block: no original text.' }}</span>
                  </div>
                </div>
                <div>
                  <div class="mb-1 text-[12px] font-semibold muted">النص المقترح</div>
                  <div class="plain proposed" :dir="lang === 'ar' ? 'rtl' : 'ltr'" :lang="lang">
                    <template v-if="lang === 'ar' ? b.proposedAr : b.proposedEn">{{ lang === 'ar' ? b.proposedAr : b.proposedEn }}</template>
                    <span v-else class="faint">{{ lang === 'ar' ? 'يُحذف القسم.' : 'The block is removed.' }}</span>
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
        <p class="m-0 text-[13.5px] leading-7">يُنشأ إصدار مسودة جديد من «{{ proposal.template.titleAr }}» بالنص المقترح ({{ proposal.blocksCount }} {{ proposal.blocksCount === 1 ? 'قسم' : 'أقسام' }}). لا يُنشر شيء: تُراجع المسودة وتُنشر بالمراجعَين من محرر الإصدار.</p>
        <div class="field"><label for="dc-prop-accept-note">ملاحظة للطبيب (اختياري)</label>
          <Textarea id="dc-prop-accept-note" v-model="note" rows="3" auto-resize maxlength="500" fluid /></div>
        <div v-if="draftExists" class="alert amber" role="alert">
          <AppIcon name="info" class="mt-1 shrink-0" />
          <div class="grow">{{ draftExists.message }} انشر المسودة الحالية أولًا، أو انقل التعديل إليها يدويًا، ثم أعد المحاولة.</div>
          <NuxtLink v-if="draftExists.versionId" :to="versionLink(draftExists.versionId)" class="link shrink-0 font-semibold">فتح المسودة الحالية</NuxtLink>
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
