<script setup lang="ts">
import type { DcProcedure, DcSpecialty } from '~/types/dc'

definePageMeta({ layout: 'panel' })
useHead({ title: 'التخصصات والإجراءات — DentLegal' })

// The Dental Consent catalogue (DENTAL_CONSENT_PLAN.md §10): specialties in display order and their procedures, with the
// local anaesthesia and radiography defaults that pre-tick the two questions in the app's wizard (the doctor decides).
const api = useApi()
const toast = useToast()

const specialties = ref<DcSpecialty[]>([])
const procedures = ref<DcProcedure[]>([])
const selectedId = ref<string | null>(null)
const loading = ref(true)
const busy = ref(false)

const selected = computed(() => specialties.value.find((s) => s.id === selectedId.value) ?? null)
const shownProcedures = computed(() => procedures.value.filter((p) => p.specialtyId === selectedId.value))
const countFor = (id: string) => procedures.value.filter((p) => p.specialtyId === id).length

const fail = (e: unknown) => toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })

async function load() {
  try {
    const [s, p] = await Promise.all([api.dc.listSpecialties(), api.dc.listProcedures()])
    specialties.value = s.sort((a, b) => a.ordinal - b.ordinal)
    procedures.value = p
    if (!selectedId.value || !s.some((x) => x.id === selectedId.value)) selectedId.value = specialties.value[0]?.id ?? null
  } catch (e) {
    fail(e)
  } finally {
    loading.value = false
  }
}
onMounted(load)

// ---------- specialties ----------
async function moveSpecialty(index: number, delta: -1 | 1) {
  const a = specialties.value[index], b = specialties.value[index + delta]
  if (!a || !b || busy.value) return
  busy.value = true
  try {
    const [ua, ub] = await Promise.all([api.dc.updateSpecialty(a.id, { ordinal: b.ordinal }), api.dc.updateSpecialty(b.id, { ordinal: a.ordinal })])
    Object.assign(a, ua); Object.assign(b, ub)
    specialties.value.sort((x, y) => x.ordinal - y.ordinal)
  } catch (e) {
    fail(e)
  } finally {
    busy.value = false
  }
}

async function toggleSpecialty(s: DcSpecialty) {
  try { Object.assign(s, await api.dc.updateSpecialty(s.id, { active: !s.active })) } catch (e) { fail(e) }
}

const specOpen = ref(false)
const specEditing = ref<DcSpecialty | null>(null)
const specForm = reactive({ code: '', nameAr: '', nameEn: '', active: true })
const specTried = ref(false)
const specErrors = computed(() => validateCatalogueEntry(specForm, 'specialty'))
const specSaving = ref(false)

function openSpecialty(s: DcSpecialty | null) {
  specEditing.value = s
  Object.assign(specForm, s ? { code: s.code, nameAr: s.nameAr, nameEn: s.nameEn, active: s.active } : { code: '', nameAr: '', nameEn: '', active: true })
  specTried.value = false
  specOpen.value = true
}

async function saveSpecialty() {
  specTried.value = true
  if (Object.keys(specErrors.value).length) return
  specSaving.value = true
  const input = { code: normalizeCatalogueCode(specForm.code, 'specialty'), nameAr: specForm.nameAr.trim(), nameEn: specForm.nameEn.trim(), active: specForm.active }
  try {
    if (specEditing.value) {
      Object.assign(specEditing.value, await api.dc.updateSpecialty(specEditing.value.id, input))
    } else {
      const ordinal = Math.max(0, ...specialties.value.map((s) => s.ordinal)) + 1
      const created = await api.dc.createSpecialty({ ...input, ordinal })
      specialties.value.push(created)
      selectedId.value = created.id
    }
    specOpen.value = false
  } catch (e) {
    fail(e)
  } finally {
    specSaving.value = false
  }
}

// ---------- procedures ----------
async function setDefault(p: DcProcedure, key: 'localAnaesthesiaDefault' | 'radiographyDefault', value: boolean) {
  const before = p[key]
  p[key] = value
  try { Object.assign(p, await api.dc.updateProcedure(p.id, { [key]: value })) } catch (e) { p[key] = before; fail(e) }
}

async function toggleProcedure(p: DcProcedure) {
  try { Object.assign(p, await api.dc.updateProcedure(p.id, { active: !p.active })) } catch (e) { fail(e) }
}

const procOpen = ref(false)
const procEditing = ref<DcProcedure | null>(null)
const procForm = reactive({ specialtyId: '', code: '', nameAr: '', nameEn: '', localAnaesthesiaDefault: false, radiographyDefault: false, active: true })
const procTried = ref(false)
const procErrors = computed(() => validateCatalogueEntry(procForm, 'procedure'))
const procSaving = ref(false)
// Radiology holds shared modules only, so it never takes a procedure.
const specialtyOptions = computed(() => specialties.value.filter((s) => s.code !== DC_MODULES_ONLY_SPECIALTY).map((s) => ({ value: s.id, label: s.nameAr })))
const canAddProcedure = computed(() => !!selected.value && selected.value.code !== DC_MODULES_ONLY_SPECIALTY)

function openProcedure(p: DcProcedure | null) {
  procEditing.value = p
  Object.assign(procForm, p
    ? { specialtyId: p.specialtyId, code: p.code, nameAr: p.nameAr, nameEn: p.nameEn, localAnaesthesiaDefault: p.localAnaesthesiaDefault, radiographyDefault: p.radiographyDefault, active: p.active }
    : { specialtyId: canAddProcedure.value ? selectedId.value ?? '' : '', code: '', nameAr: '', nameEn: '', localAnaesthesiaDefault: false, radiographyDefault: false, active: true })
  procTried.value = false
  procOpen.value = true
}

async function saveProcedure() {
  procTried.value = true
  if (Object.keys(procErrors.value).length || !procForm.specialtyId) return
  procSaving.value = true
  const input = { ...procForm, code: normalizeCatalogueCode(procForm.code, 'procedure'), nameAr: procForm.nameAr.trim(), nameEn: procForm.nameEn.trim() }
  try {
    if (procEditing.value) Object.assign(procEditing.value, await api.dc.updateProcedure(procEditing.value.id, input))
    else procedures.value.push(await api.dc.createProcedure(input))
    selectedId.value = input.specialtyId
    procOpen.value = false
  } catch (e) {
    fail(e)
  } finally {
    procSaving.value = false
  }
}
</script>

<template>
  <div>
    <PanelTopbar title="التخصصات والإجراءات" crumb="لوحة الإدارة / الإقرارات">
      <template #actions>
        <MockDataBadge />
        <Button size="small" severity="secondary" outlined @click="openSpecialty(null)"><AppIcon name="plus" :size="16" /> تخصص جديد</Button>
        <Button size="small" :disabled="!canAddProcedure" @click="openProcedure(null)"><AppIcon name="plus" :size="16" /> إجراء جديد</Button>
      </template>
    </PanelTopbar>

    <div v-if="loading" class="flex justify-center py-16"><ProgressSpinner style="width: 36px; height: 36px" /></div>
    <div v-else class="grid items-start gap-4 p-6 xl:grid-cols-[400px_1fr]">
      <section class="card !p-0 overflow-hidden">
        <div class="border-b border-line px-4 py-3"><h3 class="m-0 text-[15px] font-bold">التخصصات</h3><div class="text-xs muted">بترتيب ظهورها في التطبيق</div></div>
        <ul class="m-0 list-none p-0" aria-label="التخصصات">
          <li v-for="(s, i) in specialties" :key="s.id" class="spec-row" :class="{ on: s.id === selectedId, off: !s.active }">
            <button type="button" class="flex min-w-0 grow items-center gap-2 text-start" :aria-current="s.id === selectedId" @click="selectedId = s.id">
              <span class="num faint w-5 text-center">{{ i + 1 }}</span>
              <span class="min-w-0">
                <span class="block truncate font-semibold">{{ s.nameAr }}</span>
                <span class="block truncate text-xs muted" dir="ltr" style="text-align: start">{{ s.nameEn }} · <span class="mono">{{ s.code }}</span></span>
              </span>
              <span class="grow" />
              <span v-if="!s.active" class="badge b-gray">موقوف</span>
              <span class="badge b-teal num">{{ countFor(s.id) }}</span>
            </button>
            <div class="flex shrink-0">
              <Button size="small" text rounded severity="secondary" :disabled="i === 0 || busy" :aria-label="`نقل ${s.nameAr} لأعلى`" @click="moveSpecialty(i, -1)"><AppIcon name="chevD" :size="15" style="transform: rotate(180deg)" /></Button>
              <Button size="small" text rounded severity="secondary" :disabled="i === specialties.length - 1 || busy" :aria-label="`نقل ${s.nameAr} لأسفل`" @click="moveSpecialty(i, 1)"><AppIcon name="chevD" :size="15" /></Button>
              <Button size="small" text rounded severity="secondary" :aria-label="`تعديل ${s.nameAr}`" @click="openSpecialty(s)"><AppIcon name="pen" :size="15" /></Button>
            </div>
          </li>
        </ul>
      </section>

      <section v-if="selected" class="card !p-0 overflow-hidden">
        <div class="flex flex-wrap items-center gap-2 border-b border-line px-4 py-3">
          <h3 class="m-0 text-[15px] font-bold">إجراءات {{ selected.nameAr }}</h3>
          <span class="badge" :class="selected.active ? 'b-green' : 'b-gray'">{{ selected.active ? 'مفعّل' : 'موقوف' }}</span>
          <span class="grow" />
          <Button size="small" text :severity="selected.active ? 'danger' : undefined" :label="selected.active ? 'إيقاف التخصص' : 'تفعيل التخصص'" @click="toggleSpecialty(selected)" />
        </div>
        <DataTable :value="shownProcedures" data-key="id" row-hover>
          <template #empty><div class="py-10 text-center muted">{{ selected.code === DC_MODULES_ONLY_SPECIALTY ? 'الأشعة السنية وحدات مشتركة فقط، بلا إجراءات مستقلة.' : 'لا توجد إجراءات في هذا التخصص بعد.' }}</div></template>
          <Column header="الإجراء">
            <template #body="{ data }">
              <div class="font-semibold" :class="{ faint: !data.active }">{{ data.nameAr }}</div>
              <div class="text-xs muted" dir="ltr" style="text-align: start">{{ data.nameEn }} · <span class="mono">{{ data.code }}</span></div>
            </template>
          </Column>
          <Column header="تخدير موضعي افتراضيًا" class="col-num">
            <template #body="{ data }"><Checkbox :model-value="data.localAnaesthesiaDefault" binary :aria-label="`تخدير موضعي افتراضيًا: ${data.nameAr}`" @update:model-value="(v: boolean) => setDefault(data, 'localAnaesthesiaDefault', v)" /></template>
          </Column>
          <Column header="أشعة افتراضيًا" class="col-num">
            <template #body="{ data }"><Checkbox :model-value="data.radiographyDefault" binary :aria-label="`أشعة افتراضيًا: ${data.nameAr}`" @update:model-value="(v: boolean) => setDefault(data, 'radiographyDefault', v)" /></template>
          </Column>
          <Column header="القالب">
            <template #body="{ data }">
              <NuxtLink v-if="data.templateId" :to="`/admin/dc/templates/${data.templateId}`" class="link text-[13px]">فتح القالب</NuxtLink>
              <span v-else class="faint text-[13px]">بلا قالب</span>
            </template>
          </Column>
          <Column header="الحالة"><template #body="{ data }"><span class="badge" :class="data.active ? 'b-green' : 'b-gray'">{{ data.active ? 'مفعّل' : 'موقوف' }}</span></template></Column>
          <Column header="" class="w-px whitespace-nowrap">
            <template #body="{ data }">
              <div class="flex gap-1">
                <Button size="small" text label="تعديل" @click="openProcedure(data)" />
                <Button size="small" text :severity="data.active ? 'danger' : undefined" :label="data.active ? 'إيقاف' : 'تفعيل'" @click="toggleProcedure(data)" />
              </div>
            </template>
          </Column>
        </DataTable>
        <div class="alert teal m-3 text-[12.5px]"><AppIcon name="info" class="mt-1 shrink-0" />
          <div>القيمتان الافتراضيتان تُعلّمان سؤالي «تخدير موضعي؟» و«أشعة؟» مسبقًا في التطبيق، والقرار للطبيب. لا يكون للتخدير الموضعي أو الأشعة إقرار مستقل.</div>
        </div>
      </section>
    </div>

    <Dialog v-model:visible="specOpen" modal :header="specEditing ? 'تعديل التخصص' : 'تخصص جديد'" :style="{ width: '28rem' }" :breakpoints="{ '640px': '95vw' }">
      <form class="grid gap-3" novalidate @submit.prevent="saveSpecialty">
        <div class="field"><label for="dc-sp-code">الرمز</label><InputText id="dc-sp-code" v-model="specForm.code" dir="ltr" class="mono" maxlength="40" placeholder="oral_surgery" :invalid="specTried && !!specErrors.code" />
          <small v-if="!(specTried && specErrors.code)" class="muted">أحرف إنجليزية صغيرة وأرقام و _ . - (مثل endodontics).</small>
          <small v-if="specTried && specErrors.code" class="danger">{{ specErrors.code }}</small></div>
        <div class="field"><label for="dc-sp-ar">الاسم بالعربية</label><InputText id="dc-sp-ar" v-model="specForm.nameAr" maxlength="120" :invalid="specTried && !!specErrors.nameAr" />
          <small v-if="specTried && specErrors.nameAr" class="danger">{{ specErrors.nameAr }}</small></div>
        <div class="field"><label for="dc-sp-en">الاسم بالإنجليزية</label><InputText id="dc-sp-en" v-model="specForm.nameEn" dir="ltr" lang="en" maxlength="120" :invalid="specTried && !!specErrors.nameEn" />
          <small v-if="specTried && specErrors.nameEn" class="danger">{{ specErrors.nameEn }}</small></div>
        <label class="flex items-center gap-2 text-[13px] font-semibold"><ToggleSwitch v-model="specForm.active" input-id="dc-sp-active" /> مفعّل</label>
        <div class="flex justify-end gap-2 pt-2">
          <Button type="button" severity="secondary" outlined label="إلغاء" @click="specOpen = false" />
          <Button type="submit" label="حفظ" :loading="specSaving" />
        </div>
      </form>
    </Dialog>

    <Dialog v-model:visible="procOpen" modal :header="procEditing ? 'تعديل الإجراء' : 'إجراء جديد'" :style="{ width: '32rem' }" :breakpoints="{ '640px': '95vw' }">
      <form class="grid gap-3" novalidate @submit.prevent="saveProcedure">
        <div class="field"><label for="dc-pr-spec">التخصص</label>
          <Select v-model="procForm.specialtyId" input-id="dc-pr-spec" :options="specialtyOptions" option-label="label" option-value="value" placeholder="اختر التخصص" :invalid="procTried && !procForm.specialtyId" />
          <small v-if="procTried && !procForm.specialtyId" class="danger">اختر التخصص.</small></div>
        <div class="field"><label for="dc-pr-code">الرمز</label><InputText id="dc-pr-code" v-model="procForm.code" dir="ltr" class="mono" maxlength="60" placeholder="ENDO-RCT" :invalid="procTried && !!procErrors.code" />
          <small v-if="!(procTried && procErrors.code)" class="muted">أحرف إنجليزية كبيرة وأرقام و _ . - (مثل ENDO-RCT).</small>
          <small v-if="procTried && procErrors.code" class="danger">{{ procErrors.code }}</small></div>
        <div class="field"><label for="dc-pr-ar">الاسم بالعربية</label><InputText id="dc-pr-ar" v-model="procForm.nameAr" maxlength="160" :invalid="procTried && !!procErrors.nameAr" />
          <small v-if="procTried && procErrors.nameAr" class="danger">{{ procErrors.nameAr }}</small></div>
        <div class="field"><label for="dc-pr-en">الاسم بالإنجليزية</label><InputText id="dc-pr-en" v-model="procForm.nameEn" dir="ltr" lang="en" maxlength="160" :invalid="procTried && !!procErrors.nameEn" />
          <small v-if="procTried && procErrors.nameEn" class="danger">{{ procErrors.nameEn }}</small></div>
        <div class="flex flex-wrap gap-5 text-[13px]">
          <label class="flex items-center gap-2"><Checkbox v-model="procForm.localAnaesthesiaDefault" binary input-id="dc-pr-la" /> تخدير موضعي افتراضيًا</label>
          <label class="flex items-center gap-2"><Checkbox v-model="procForm.radiographyDefault" binary input-id="dc-pr-rad" /> أشعة افتراضيًا</label>
          <label class="flex items-center gap-2"><ToggleSwitch v-model="procForm.active" input-id="dc-pr-active" /> مفعّل</label>
        </div>
        <div class="flex justify-end gap-2 pt-2">
          <Button type="button" severity="secondary" outlined label="إلغاء" @click="procOpen = false" />
          <Button type="submit" label="حفظ" :loading="procSaving" />
        </div>
      </form>
    </Dialog>
  </div>
</template>

<style scoped>
.field { display: grid; gap: 6px; }
.field > label { font-size: 13px; font-weight: 600; }
.spec-row { display: flex; align-items: center; gap: 4px; padding: 6px 10px 6px 6px; border-bottom: 1px solid var(--line); font-size: 13.5px; }
.spec-row:last-child { border-bottom: 0; }
.spec-row.on { background: var(--teal-50); box-shadow: inset -3px 0 0 var(--teal-600); }
.spec-row.off { opacity: .65; }
.spec-row > button { background: none; border: 0; padding: 4px; cursor: pointer; font: inherit; color: inherit; }
</style>
