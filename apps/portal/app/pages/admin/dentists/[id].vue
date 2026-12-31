<script setup lang="ts">
import type { AddonPack, CreditLine, DentistDetail, UserStatus } from '~/types/api'

definePageMeta({ layout: 'panel' })

// One dentist: profile (editable), AI credits (one-time allowance + add-ons), and where every credit went.
const route = useRoute()
const api = useApi()
const auth = useAuthStore()
const canGrant = computed(() => auth.can('admin.credits.manage'))
const toast = useToast()
const id = computed(() => String(route.params.id))

const dentist = ref<DentistDetail | null>(null)
const loading = ref(true)
const lines = ref<CreditLine[]>([])
const nextCursor = ref<string | null>(null)
const historyLoading = ref(false)
const typeFilter = ref<CreditLine['type'] | 'all'>('all')
const expanded = ref<Record<string, boolean>>({})
const packs = ref<AddonPack[]>([])

useHead(() => ({ title: `${dentist.value?.name ?? 'الطبيب'} — DentLegal` }))

const typeOptions = [
  { label: 'الكل', value: 'all' }, { label: 'الاستخدام', value: 'usage' }, { label: 'الإضافات', value: 'addon' }, { label: 'الرصيد الأساسي', value: 'allowance' },
]
const SPECIALTIES = ['طب أسنان عام', 'جراحة وزراعة الأسنان', 'جراحة الفم', 'تقويم الأسنان', 'علاج الجذور', 'طب أسنان الأطفال', 'اللثة', 'طب أسنان تجميلي', 'التركيبات']
const thousands = (n: number) => n.toLocaleString('en-US')
const CALL_STATUS: Record<string, string> = { succeeded: 'نجح', ok: 'نجح', answered: 'نجح', needs_attention: 'يحتاج انتباهًا', refused: 'اعتذار', failed: 'فشل', superseded: 'أُعيدت المحاولة' }
const usd = (n: number) => `$${n.toFixed(n < 1 ? 4 : 2)}`

async function load() {
  loading.value = true
  try {
    dentist.value = await api.admin.getDentist(id.value)
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}

async function loadHistory(more = false) {
  historyLoading.value = true
  try {
    const res = await api.admin.creditHistory(id.value, { type: typeFilter.value === 'all' ? undefined : typeFilter.value, cursor: more ? nextCursor.value : null })
    lines.value = more ? [...lines.value, ...res.rows] : res.rows
    nextCursor.value = res.nextCursor
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    historyLoading.value = false
  }
}

async function loadPacks() {
  try {
    packs.value = (await api.admin.listAddonPacks()).filter((p) => p.active)
  } catch {
    // The dialog falls back to a custom amount.
  }
}
onMounted(() => Promise.all([load(), loadHistory(), loadPacks()]))
watch(typeFilter, () => loadHistory())

// --- profile ------------------------------------------------------------------------------------------------------
const editOpen = ref(false)
const saving = ref(false)
const form = reactive({ name: '', phone: '', email: '', specialty: '', city: '', facilityName: '', scfhsLicenseNo: '' })
function openEdit() {
  const d = dentist.value
  if (!d) return
  Object.assign(form, {
    name: d.name, phone: (d.phone ?? '').replace(/^\+966/, ''), email: d.email ?? '', specialty: d.specialty ?? '', city: d.city ?? '',
    facilityName: d.facilityName ?? '', scfhsLicenseNo: d.scfhsLicenseNo ?? '',
  })
  editOpen.value = true
}
const phoneValid = computed(() => /^5\d{8}$/.test(form.phone.replace(/\s/g, '')))
async function saveProfile() {
  saving.value = true
  try {
    dentist.value = await api.admin.updateDentist(id.value, {
      name: form.name.trim(), phone: `+966${form.phone.replace(/\s/g, '')}`, email: form.email.trim() || null, specialty: form.specialty || null,
      city: form.city.trim() || null, facilityName: form.facilityName.trim() || null, scfhsLicenseNo: form.scfhsLicenseNo.trim() || null,
    })
    editOpen.value = false
    toast.add({ severity: 'success', summary: 'تم حفظ الملف', life: 2500 })
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    saving.value = false
  }
}

// --- credits ------------------------------------------------------------------------------------------------------
const allowanceOpen = ref(false)
const allowanceForm = reactive({ credits: 0, note: '' })
function openAllowance() {
  allowanceForm.credits = dentist.value?.credits.allowance ?? 0
  allowanceForm.note = ''
  allowanceOpen.value = true
}

const addonOpen = ref(false)
const addonForm = reactive({ mode: 'pack' as 'pack' | 'custom', packId: '', credits: 100, priceSar: null as number | null, note: '' })
const selectedPack = computed(() => packs.value.find((p) => p.id === addonForm.packId))
function openAddon() {
  Object.assign(addonForm, { mode: packs.value.length ? 'pack' : 'custom', packId: packs.value[0]?.id ?? '', credits: 100, priceSar: null, note: '' })
  addonOpen.value = true
}

const granting = ref(false)
async function afterGrant(line: CreditLine) {
  if (typeFilter.value === 'all' || typeFilter.value === line.type) lines.value.unshift(line)
  await load()
}
async function saveAllowance() {
  granting.value = true
  try {
    const { line } = await api.admin.setAllowance(id.value, allowanceForm.credits, allowanceForm.note.trim())
    allowanceOpen.value = false
    await afterGrant(line)
    toast.add({ severity: 'success', summary: 'تم تحديث الرصيد الأساسي', life: 2500 })
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    granting.value = false
  }
}
async function grantAddon() {
  granting.value = true
  try {
    const input = addonForm.mode === 'pack'
      ? { packId: addonForm.packId, note: addonForm.note.trim() }
      : { credits: addonForm.credits, priceSar: addonForm.priceSar, note: addonForm.note.trim() }
    const { line } = await api.admin.grantAddon(id.value, input)
    addonOpen.value = false
    await afterGrant(line)
    toast.add({ severity: 'success', summary: `أُضيفت ${formatCredits(line.amount)} نقطة`, life: 2500 })
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    granting.value = false
  }
}

function lineTitle(l: CreditLine): string {
  if (l.type === 'usage') return CREDIT_OPERATION[l.operation ?? ''] ?? 'استخدام'
  if (l.type === 'addon') return l.packName ? `إضافة: ${l.packName}` : 'إضافة رصيد'
  return 'تعديل الرصيد الأساسي'
}
function exportCsv() {
  downloadCsv(`dentlegal-credits-${id.value}.csv`,
    ['التاريخ', 'النوع', 'العملية', 'النتيجة', 'النقاط', 'التكلفة الفعلية (نقطة)', 'التكلفة $', 'رموز الإدخال', 'رموز الإخراج', 'قراءة من الذاكرة', 'كتابة في الذاكرة', 'الرصيد بعد', 'ملاحظة'],
    lines.value.map((l) => [l.createdAt, CREDIT_LINE_TYPE[l.type].label, lineTitle(l), l.waived ? 'لم تُخصم' : (l.outcome ?? ''), l.amount, l.cost ?? '', l.costUsd ?? '',
      l.tokens?.input ?? '', l.tokens?.output ?? '', l.tokens?.cacheRead ?? '', l.tokens?.cacheWrite ?? '', l.balanceAfter, l.note ?? '']))
}
</script>

<template>
  <div>
    <PanelTopbar :title="dentist?.name ?? 'الطبيب'" crumb="لوحة الإدارة / الأطباء">
      <template #actions>
        <MockDataBadge />
        <Button size="small" severity="secondary" outlined @click="navigateTo('/admin/dentists')"><AppIcon name="arrowL" :size="16" class="rotate-180" /> الأطباء</Button>
      </template>
    </PanelTopbar>

    <div v-if="loading && !dentist" class="p-6"><Skeleton height="10rem" /></div>
    <div v-else-if="dentist" class="flex flex-col gap-4 p-6">
      <div class="grid gap-4 sm:grid-cols-2 xl:grid-cols-4">
        <KpiCard icon="zap" :value="formatCredits(dentist.credits.available)" label="النقاط المتاحة"
          :detail="dentist.credits.held ? `${formatCredits(dentist.credits.held)} محجوزة لطلبات جارية` : `من ${formatCredits(dentist.credits.allowance + dentist.credits.addons)} نقطة إجمالًا`" />
        <KpiCard icon="activity" :value="formatCredits(dentist.credits.used)" label="النقاط المستخدمة" :detail="`${dentist.usage.requests} طلبًا · ${usd(dentist.usage.costUsd)}`" />
        <KpiCard icon="layers" :value="formatCredits(dentist.credits.addonsRemaining)" label="رصيد الإضافات المتبقي" :detail="`من ${formatCredits(dentist.credits.addons)} نقطة مضافة`" />
        <KpiCard icon="sparkles" :value="thousands(dentist.usage.tokens.input + dentist.usage.tokens.cacheRead + dentist.usage.tokens.cacheWrite)" label="رموز الإدخال"
          :detail="`${thousands(dentist.usage.tokens.output)} رمز إخراج`" />
      </div>

      <div class="grid gap-4 xl:grid-cols-3">
        <section class="card">
          <div class="card-head">
            <h3>الملف الشخصي</h3>
            <Button v-if="auth.can('admin.accounts.manage')" size="small" text @click="openEdit"><AppIcon name="pen" :size="15" /> تعديل</Button>
          </div>
          <dl class="profile">
            <dt>الحالة</dt><dd><span class="badge" :class="USER_STATUS[dentist.status as UserStatus].cls">{{ USER_STATUS[dentist.status as UserStatus].label }}</span></dd>
            <dt>الجوال</dt><dd class="num">{{ dentist.phone ?? '—' }}</dd>
            <dt>البريد</dt><dd class="mono">{{ dentist.email ?? '—' }}</dd>
            <dt>التخصص</dt><dd>{{ dentist.specialty ?? '—' }}</dd>
            <dt>المدينة</dt><dd>{{ dentist.city ?? '—' }}</dd>
            <dt>المنشأة</dt><dd>{{ dentist.facilityName ?? '—' }}</dd>
            <dt>رقم الترخيص</dt><dd class="mono">{{ dentist.scfhsLicenseNo ?? '—' }}</dd>
            <dt>تاريخ الانضمام</dt><dd><DualDate :value="dentist.joinedAt" /></dd>
            <dt>القضايا / الاستشارات</dt><dd>{{ dentist.cases }} / {{ dentist.consultations }}</dd>
          </dl>
        </section>

        <section class="card xl:col-span-2">
          <div class="card-head">
            <h3>نقاط AI</h3>
            <div class="flex gap-2">
              <Button v-if="canGrant" size="small" severity="secondary" outlined @click="openAllowance">تعديل الرصيد الأساسي</Button>
              <Button v-if="canGrant" size="small" @click="openAddon"><AppIcon name="plus" :size="15" /> إضافة رصيد</Button>
            </div>
          </div>
          <div class="grid gap-4 sm:grid-cols-2">
            <div class="bucket">
              <div class="flex items-baseline justify-between"><span class="font-semibold">الرصيد الأساسي</span><span class="text-xs muted">لمرة واحدة · يُستخدم أولًا</span></div>
              <ProgressBar :value="dentist.credits.allowance ? Math.min(100, (dentist.credits.allowanceUsed / dentist.credits.allowance) * 100) : 0" :show-value="false" style="height: 8px" />
              <div class="text-sm">متبقٍّ <b>{{ formatCredits(dentist.credits.allowanceRemaining) }}</b> من {{ formatCredits(dentist.credits.allowance) }}</div>
            </div>
            <div class="bucket">
              <div class="flex items-baseline justify-between"><span class="font-semibold">الإضافات</span><span class="text-xs muted">لا تنتهي · تُستخدم بعد الأساسي</span></div>
              <ProgressBar :value="dentist.credits.addons ? Math.min(100, (dentist.credits.addonsUsed / dentist.credits.addons) * 100) : 0" :show-value="false" style="height: 8px" />
              <div class="text-sm">متبقٍّ <b>{{ formatCredits(dentist.credits.addonsRemaining) }}</b> من {{ formatCredits(dentist.credits.addons) }}</div>
            </div>
          </div>
          <p class="mt-4 text-xs muted">
            النقطة = 0.01 دولار من تكلفة نموذج Claude. قبل كل طلب يُحجز الحد الأقصى ({{ dentist.credits.holds.consult }} نقطة للاستشارة، {{ dentist.credits.holds.case }} للقضية)،
            ثم تُخصم التكلفة الفعلية ويُعاد الباقي. الطلبات الفاشلة أو المعتذر عنها لا تُخصم، وتُسجَّل تكلفتها للمتابعة
            (غير المخصوم حتى الآن: {{ formatCredits(dentist.usage.waived) }} نقطة).
          </p>
        </section>
      </div>

      <section class="card !p-0 overflow-hidden">
        <div class="flex flex-wrap items-center justify-between gap-3 border-b border-line p-3">
          <h3 class="m-0 text-[15px] font-bold">سجل النقاط</h3>
          <div class="flex flex-wrap items-center gap-2">
            <SelectButton v-model="typeFilter" :options="typeOptions" option-label="label" option-value="value" :allow-empty="false" size="small" aria-label="نوع الحركة" />
            <Button size="small" severity="secondary" outlined :disabled="!lines.length" @click="exportCsv"><AppIcon name="download" :size="16" /> CSV</Button>
          </div>
        </div>
        <DataTable v-model:expanded-rows="expanded" :value="lines" :loading="historyLoading" data-key="id" row-hover>
          <template #empty><div class="py-10 text-center muted">لا توجد حركات.</div></template>
          <Column expander class="w-px" />
          <Column header="التاريخ"><template #body="{ data }"><span class="whitespace-nowrap">{{ formatRelative(data.createdAt) }}</span></template></Column>
          <Column header="الحركة">
            <template #body="{ data }">
              <div class="flex flex-wrap items-center gap-2">
                <span class="badge" :class="CREDIT_LINE_TYPE[data.type as CreditLine['type']].cls">{{ CREDIT_LINE_TYPE[data.type as CreditLine['type']].label }}</span>
                <span class="font-semibold">{{ lineTitle(data) }}</span>
                <span v-if="data.waived" class="badge b-amber">لم تُخصم · {{ data.outcome === 'refused' ? 'اعتذار' : 'فشل' }}</span>
              </div>
              <div v-if="data.note || data.actor" class="text-xs muted">{{ data.note }}<template v-if="data.actor"> · بواسطة {{ data.actor }}</template></div>
            </template>
          </Column>
          <Column header="Tokens (input / output)" class="col-num">
            <template #body="{ data }">
              <span v-if="data.tokens" class="num">{{ thousands(data.tokens.input + data.tokens.cacheRead + data.tokens.cacheWrite) }} / {{ thousands(data.tokens.output) }}</span>
              <span v-else class="faint">—</span>
            </template>
          </Column>
          <Column header="التكلفة الفعلية" class="col-num">
            <template #body="{ data }">
              <template v-if="data.cost !== undefined"><div>{{ formatCredits(data.cost) }} نقطة</div><div class="text-xs muted num">{{ usd(data.costUsd) }}</div></template>
              <span v-else-if="data.priceSar" class="text-sm">{{ data.priceSar }} ر.س</span>
              <span v-else class="faint">—</span>
            </template>
          </Column>
          <Column header="التغيير" class="col-num">
            <template #body="{ data }">
              <span class="font-semibold num" :class="{ danger: data.amount < 0 }">{{ data.amount > 0 ? '+' : '' }}{{ formatCredits(data.amount) }}</span>
            </template>
          </Column>
          <Column header="الرصيد بعدها" class="col-num"><template #body="{ data }"><span class="num">{{ formatCredits(data.balanceAfter) }}</span></template></Column>
          <template #expansion="{ data }">
            <div v-if="data.calls?.length" class="px-4 py-2">
              <div class="mb-2 text-xs muted">
                الخصم: {{ formatCredits(data.fromAllowance) }} من الأساسي · {{ formatCredits(data.fromAddons) }} من الإضافات.
                التكلفة = Tokens × سعر النموذج لكل مليون token (Input $4، Output $20، Cache read $0.20، Cache write $5).
              </div>
              <table class="calls">
                <thead><tr><th>الاستدعاء</th><th>الحالة</th><th>Input</th><th>Cache read</th><th>Cache write</th><th>Output</th><th>التكلفة</th></tr></thead>
                <tbody>
                  <tr v-for="(c, i) in (data as CreditLine).calls" :key="i">
                    <td>{{ i + 1 }}</td><td>{{ CALL_STATUS[c.status] ?? c.status }}</td><td><span class="num">{{ thousands(c.inputTokens) }}</span></td>
                    <td><span class="num">{{ thousands(c.cacheReadTokens) }}</span></td><td><span class="num">{{ thousands(c.cacheWriteTokens) }}</span></td>
                    <td><span class="num">{{ thousands(c.outputTokens) }}</span></td><td><span class="num">{{ usd(c.costUsd) }}</span> · {{ formatCredits(c.cost) }} نقطة</td>
                  </tr>
                </tbody>
              </table>
            </div>
            <div v-else class="px-4 py-2 text-sm muted">لا توجد استدعاءات لهذه الحركة.</div>
          </template>
        </DataTable>
        <div v-if="nextCursor" class="border-t border-line p-3 text-center">
          <Button size="small" text :loading="historyLoading" label="عرض المزيد" @click="loadHistory(true)" />
        </div>
      </section>
    </div>

    <Dialog v-model:visible="editOpen" modal header="تعديل الملف الشخصي" :style="{ width: '34rem' }" :breakpoints="{ '640px': '95vw' }">
      <form class="grid gap-3" @submit.prevent="saveProfile">
        <label class="field"><span>الاسم</span><InputText v-model="form.name" required minlength="3" /></label>
        <label class="field"><span>الجوال</span>
          <InputGroup dir="ltr"><InputGroupAddon>+966</InputGroupAddon><InputText v-model="form.phone" inputmode="numeric" placeholder="5XXXXXXXX" :invalid="!!form.phone && !phoneValid" /></InputGroup>
        </label>
        <label class="field"><span>البريد (اختياري)</span><InputText v-model="form.email" type="email" dir="ltr" /></label>
        <div class="grid gap-3 sm:grid-cols-2">
          <label class="field"><span>التخصص</span><Select v-model="form.specialty" :options="SPECIALTIES" editable /></label>
          <label class="field"><span>المدينة</span><InputText v-model="form.city" /></label>
        </div>
        <label class="field"><span>المنشأة</span><InputText v-model="form.facilityName" /></label>
        <label class="field"><span>رقم الترخيص المهني</span><InputText v-model="form.scfhsLicenseNo" dir="ltr" /></label>
        <div class="flex justify-end gap-2 pt-2">
          <Button type="button" severity="secondary" outlined label="إلغاء" @click="editOpen = false" />
          <Button type="submit" label="حفظ" :loading="saving" :disabled="form.name.trim().length < 3 || !phoneValid" />
        </div>
      </form>
    </Dialog>

    <Dialog v-model:visible="allowanceOpen" modal header="تعديل الرصيد الأساسي" :style="{ width: '28rem' }" :breakpoints="{ '640px': '95vw' }">
      <form class="grid gap-3" @submit.prevent="saveAllowance">
        <p class="m-0 text-sm muted">الرصيد الأساسي يُمنح مرة واحدة ولا يتجدد. ما استُخدم منه يبقى محسوبًا: المستخدم حتى الآن {{ formatCredits(dentist?.credits.allowanceUsed ?? 0) }} نقطة.</p>
        <label class="field"><span>إجمالي الرصيد الأساسي (نقطة)</span><InputNumber locale="en-US" v-model="allowanceForm.credits" :min="0" :max="10000000" :max-fraction-digits="2" /></label>
        <label class="field"><span>ملاحظة (اختياري)</span><InputText v-model="allowanceForm.note" maxlength="240" /></label>
        <div class="flex justify-end gap-2 pt-2">
          <Button type="button" severity="secondary" outlined label="إلغاء" @click="allowanceOpen = false" />
          <Button type="submit" label="حفظ" :loading="granting" />
        </div>
      </form>
    </Dialog>

    <Dialog v-model:visible="addonOpen" modal header="إضافة رصيد" :style="{ width: '30rem' }" :breakpoints="{ '640px': '95vw' }">
      <form class="grid gap-3" @submit.prevent="grantAddon">
        <p class="m-0 text-sm muted">للأطباء الذين دفعوا خارج التطبيق. الإضافات لا تنتهي وتُستخدم بعد نفاد الرصيد الأساسي.</p>
        <SelectButton v-model="addonForm.mode" :options="[{ label: 'باقة', value: 'pack' }, { label: 'كمية مخصّصة', value: 'custom' }]" option-label="label" option-value="value" :allow-empty="false" size="small" />
        <template v-if="addonForm.mode === 'pack'">
          <label class="field"><span>الباقة</span>
            <Select v-model="addonForm.packId" :options="packs" option-label="name" option-value="id" placeholder="اختر باقة" empty-message="لا توجد باقات مفعّلة" />
          </label>
          <div v-if="selectedPack" class="alert teal text-sm">{{ formatCredits(selectedPack.credits) }} نقطة<template v-if="selectedPack.priceSar"> · {{ selectedPack.priceSar }} ر.س</template></div>
        </template>
        <template v-else>
          <label class="field"><span>عدد النقاط</span><InputNumber locale="en-US" v-model="addonForm.credits" :min="1" :max="10000000" /></label>
          <label class="field"><span>المبلغ المدفوع (ر.س، اختياري)</span><InputNumber locale="en-US" v-model="addonForm.priceSar" :min="0" :max-fraction-digits="2" /></label>
        </template>
        <label class="field"><span>ملاحظة (مثل رقم الحوالة)</span><InputText v-model="addonForm.note" maxlength="240" /></label>
        <div class="flex justify-end gap-2 pt-2">
          <Button type="button" severity="secondary" outlined label="إلغاء" @click="addonOpen = false" />
          <Button type="submit" label="إضافة" :loading="granting" :disabled="addonForm.mode === 'pack' ? !addonForm.packId : !(addonForm.credits > 0)" />
        </div>
      </form>
    </Dialog>
  </div>
</template>

<style scoped>
.profile { display: grid; grid-template-columns: auto 1fr; gap: 8px 16px; margin: 0; font-size: 14px; }
.profile dt { color: var(--muted); }
.profile dd { margin: 0; }
.bucket { display: grid; gap: 8px; padding: 14px; border: 1px solid var(--line); border-radius: var(--radius-lg); }
.field { display: grid; gap: 6px; font-size: 13px; font-weight: 600; }
.calls { width: 100%; border-collapse: collapse; font-size: 12.5px; }
.calls th, .calls td { padding: 6px 8px; border-bottom: 1px solid var(--line); text-align: start; }
.calls th { color: var(--muted); font-weight: 600; }
</style>
