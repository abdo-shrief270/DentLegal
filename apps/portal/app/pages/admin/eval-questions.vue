<script setup lang="ts">
import type { EvalCandidate, EvalCandidateInput } from '~/types/api'

definePageMeta({ layout: 'panel' })
useHead({ title: 'أسئلة الـ Evals — DentLegal' })

// Questions the admins write from «غير مفيدة» feedback, exported as YAML for ai/evals (feedback_v1.yaml).
const api = useApi()
const toast = useToast()
const confirm = useConfirm()
const route = useRoute()
const rows = ref<EvalCandidate[]>([])
const loading = ref(true)
const dialogOpen = ref(false)
const saving = ref(false)
const exporting = ref(false)

interface GoldRow { source: string; article: number | null; paragraph: string }
const blank = () => ({ ratingId: null as string | null, topic: '', question: '', answerable: true, gold: [{ source: 'HPPL', article: null, paragraph: '' }] as GoldRow[], notes: '' })
const form = reactive(blank())

const SOURCE = /^[A-Z][A-Z0-9_]*$/
const valid = computed(() => form.question.trim().length >= 10
  && form.gold.every((g) => SOURCE.test(g.source))
  && (!form.answerable || form.gold.length > 0))

onMounted(async () => {
  try { rows.value = await api.admin.listEvalCandidates() } catch (e) { toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 }) } finally { loading.value = false }
  const rating = route.query.rating
  if (typeof rating === 'string' && rating) open(rating)
})

function open(ratingId: string | null = null) {
  Object.assign(form, blank(), { ratingId })
  dialogOpen.value = true
}

async function save() {
  if (!valid.value) return
  saving.value = true
  const input: EvalCandidateInput = {
    ratingId: form.ratingId,
    topic: form.topic.trim(),
    question: form.question.trim(),
    answerable: form.answerable,
    gold: form.answerable ? form.gold.map((g) => ({ source: g.source, ...(g.article ? { article: g.article } : {}), ...(g.paragraph.trim() ? { paragraph: g.paragraph.trim() } : {}) })) : [],
    notes: form.notes.trim() || null,
  }
  try {
    rows.value.unshift(await api.admin.createEvalCandidate(input))
    dialogOpen.value = false
    toast.add({ severity: 'success', summary: 'أُضيف السؤال.', life: 3000 })
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    saving.value = false
  }
}

function remove(row: EvalCandidate) {
  confirm.require({
    header: 'حذف السؤال',
    message: 'سيُحذف السؤال من القائمة ولن يظهر في التصدير القادم.',
    acceptProps: { label: 'حذف', severity: 'danger' },
    rejectProps: { label: 'إلغاء', severity: 'secondary', outlined: true },
    accept: async () => {
      try {
        await api.admin.deleteEvalCandidate(row.id)
        rows.value = rows.value.filter((r) => r.id !== row.id)
      } catch (e) {
        toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
      }
    },
  })
}

async function exportYaml() {
  exporting.value = true
  try {
    const yaml = await api.admin.exportEvalCandidates()
    const url = URL.createObjectURL(new Blob([yaml], { type: 'application/yaml' }))
    const a = document.createElement('a')
    a.href = url
    a.download = 'feedback_v1.yaml'
    a.click()
    URL.revokeObjectURL(url)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    exporting.value = false
  }
}

const goldText = (r: EvalCandidate) => r.gold.map((g) => [g.source, g.article && `م${g.article}`, g.paragraph && `ف${g.paragraph}`].filter(Boolean).join(' ')).join('، ') || '—'
</script>

<template>
  <div>
    <PanelTopbar title="أسئلة الـ Evals" crumb="لوحة الإدارة / الجودة">
      <template #actions>
        <MockDataBadge />
        <Button size="small" severity="secondary" outlined :loading="exporting" :disabled="!rows.length" @click="exportYaml"><AppIcon name="download" :size="16" /> تصدير YAML</Button>
        <Button size="small" @click="open()"><AppIcon name="plus" :size="16" /> سؤال جديد</Button>
      </template>
    </PanelTopbar>

    <div class="flex flex-col gap-4 p-6">
      <div class="alert amber text-[13px] leading-7">
        اكتب السؤال بصياغة جديدة ببيانات مصطنعة، ولا تنسخ سؤال الطبيب كما هو: لا أسماء مرضى ولا تواريخ أو تفاصيل حقيقية. يُصدَّر الملف إلى
        <bdi dir="ltr">ai/evals/feedback_v1.yaml</bdi> ويُشغَّل مع باقي أسئلة الـ Evals، أو مباشرة من صفحة «Evals».
      </div>

      <div class="card !p-0 overflow-hidden">
        <DataTable :value="rows" :loading="loading" data-key="id" paginator :rows="10">
          <template #empty><div class="py-10 text-center muted">لا توجد أسئلة بعد. افتح تقييمًا «غير مفيد» واختر «إضافة سؤال eval».</div></template>
          <Column header="أُضيف"><template #body="{ data: r }"><DualDate :value="r.createdAt" /></template></Column>
          <Column field="question" header="السؤال" style="min-width: 18rem" />
          <Column header="النوع"><template #body="{ data: r }"><span class="badge" :class="r.answerable ? 'b-teal' : 'b-amber'">{{ r.answerable ? 'يُجاب' : 'يُعتذر عنه' }}</span></template></Column>
          <Column header="المصادر المتوقعة"><template #body="{ data: r }"><bdi>{{ goldText(r) }}</bdi></template></Column>
          <Column field="notes" header="ملاحظات"><template #body="{ data: r }"><span class="text-[13px] muted">{{ r.notes ?? '—' }}</span></template></Column>
          <Column header="" style="width: 3rem">
            <template #body="{ data: r }"><Button text rounded severity="danger" size="small" aria-label="حذف" @click="remove(r)"><AppIcon name="trash" :size="16" /></Button></template>
          </Column>
        </DataTable>
      </div>
    </div>

    <Dialog v-model:visible="dialogOpen" modal header="سؤال eval جديد" :style="{ width: '36rem' }" :breakpoints="{ '640px': '95vw' }">
      <form class="grid gap-3" @submit.prevent="save">
        <p v-if="form.ratingId" class="text-[13px] muted">مرتبط بالتقييم <bdi dir="ltr">{{ form.ratingId }}</bdi>.</p>
        <label class="field"><span>السؤال (صياغة مصطنعة)</span><Textarea v-model="form.question" fluid rows="3" auto-resize required minlength="10" maxlength="600" /></label>
        <div class="grid gap-3 sm:grid-cols-2">
          <label class="field"><span>الموضوع (اختياري)</span><InputText v-model="form.topic" fluid maxlength="60" placeholder="advertising" dir="ltr" /></label>
          <div class="field">
            <span>المتوقع</span>
            <SelectButton v-model="form.answerable" :options="[{ label: 'يُجاب', value: true }, { label: 'يُعتذر عنه', value: false }]" option-label="label" option-value="value" :allow-empty="false" size="small" />
          </div>
        </div>
        <fieldset v-if="form.answerable" class="grid gap-2">
          <legend class="mb-1 text-[13px] font-semibold">المصادر المتوقعة</legend>
          <div v-for="(g, i) in form.gold" :key="i" class="grid grid-cols-[minmax(0,1fr)_minmax(0,1fr)_minmax(0,1fr)_2.25rem] items-center gap-2">
            <InputText v-model="g.source" placeholder="HPPL" dir="ltr" fluid aria-label="رمز المصدر" :invalid="!SOURCE.test(g.source)" />
            <InputNumber locale="en-US" v-model="g.article" placeholder="المادة" :min="1" :max="999" :use-grouping="false" fluid aria-label="رقم المادة" />
            <InputText v-model="g.paragraph" placeholder="الفقرة" maxlength="20" fluid aria-label="الفقرة" />
            <Button v-if="form.gold.length > 1" text rounded severity="secondary" size="small" aria-label="إزالة المصدر" @click="form.gold.splice(i, 1)"><AppIcon name="trash" :size="15" /></Button>
          </div>
          <Button v-if="form.gold.length < 5" text size="small" class="justify-self-start" @click="form.gold.push({ source: '', article: null, paragraph: '' })"><AppIcon name="plus" :size="15" /> مصدر آخر</Button>
        </fieldset>
        <label class="field"><span>ملاحظات (اختياري)</span><Textarea v-model="form.notes" fluid rows="2" auto-resize maxlength="1000" placeholder="ما الخطأ في الإجابة الأصلية؟" /></label>
        <div class="flex justify-end gap-2 pt-2">
          <Button type="button" severity="secondary" outlined label="إلغاء" @click="dialogOpen = false" />
          <Button type="submit" label="إضافة" :loading="saving" :disabled="!valid" />
        </div>
      </form>
    </Dialog>
  </div>
</template>

<style scoped>
.field { display: grid; gap: 6px; font-size: 13px; font-weight: 600; }
</style>
