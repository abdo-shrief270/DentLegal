<script setup lang="ts">
import type { DcImportIssue, DcImportResult } from '~/types/dc'
import { ApiError } from '~/types/client'

definePageMeta({ layout: 'panel' })
useHead({ title: 'استيراد قالب — DentLegal' })

// One template file → a draft version (docs/dental-consent-api.md §6, POST /import). A dry run validates first and lists
// line-numbered errors and warnings; the import itself is enabled once the same text has passed a dry run.
const api = useApi()
const toast = useToast()

const text = ref('')
const fileName = ref('')
const checking = ref(false)
const importing = ref(false)
const checkedText = ref<string | null>(null)
const result = ref<{ ok: boolean; errors: DcImportIssue[]; warnings: DcImportIssue[]; code: string | null; existing: boolean } | null>(null)
const imported = ref<DcImportResult | null>(null)

const lines = computed(() => text.value.replace(/\r\n?/g, '\n').split('\n'))
const excerpt = (line: number | null) => (line ? lines.value[line - 1]?.trim().slice(0, 80) ?? '' : '')
const canImport = computed(() => !!result.value?.ok && checkedText.value === text.value)
// The server's limit (TemplateFileParser::MAX_BYTES).
const MAX_BYTES = 256 * 1024

watch(text, () => { imported.value = null })

async function onFile(event: Event) {
  const input = event.target as HTMLInputElement
  const file = input.files?.[0]
  input.value = ''
  if (!file) return
  if (file.size > MAX_BYTES) { toast.add({ severity: 'error', summary: 'الملف أكبر من 256 كيلوبايت.', life: 4000 }); return }
  text.value = await file.text()
  fileName.value = file.name
  result.value = null
}

// 422 template_import_invalid carries both lists in details (line is 1-based, null for the whole file).
function invalidResult(e: ApiError) {
  const errors = (e.details.errors as DcImportIssue[] | undefined) ?? []
  return { ok: false, errors: errors.length ? errors : [{ line: null, message: e.message }], warnings: (e.details.warnings as DcImportIssue[] | undefined) ?? [], code: null, existing: false }
}

async function dryRun() {
  checking.value = true
  const sent = text.value
  try {
    const res = await api.dc.importTemplate(sent, true)
    result.value = { ok: true, errors: [], warnings: res.warnings, code: res.code, existing: !!res.templateId }
  } catch (e) {
    if (e instanceof ApiError && e.code === 'template_import_invalid') {
      result.value = invalidResult(e)
    } else {
      result.value = null
      toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
    }
  } finally {
    checkedText.value = sent
    checking.value = false
  }
}

async function runImport() {
  importing.value = true
  try {
    imported.value = await api.dc.importTemplate(text.value, false)
    result.value = null
    checkedText.value = null
    toast.add({ severity: 'success', summary: 'استُورد القالب مسودةً', detail: 'راجع أقسامها في المحرر ثم انشرها.', life: 3500 })
  } catch (e) {
    if (e instanceof ApiError && e.code === 'template_import_invalid') {
      result.value = invalidResult(e)
    }
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    importing.value = false
  }
}

function useSample() {
  text.value = DC_IMPORT_SAMPLE
  fileName.value = ''
  result.value = null
}
</script>

<template>
  <div>
    <PanelTopbar title="استيراد قالب" crumb="لوحة الإدارة / الإقرارات">
      <template #actions>
        <MockDataBadge />
        <Button size="small" severity="secondary" outlined @click="navigateTo('/admin/dc/templates')"><AppIcon name="chevR" :size="15" /> القوالب</Button>
      </template>
    </PanelTopbar>

    <div class="grid items-start gap-4 p-6 xl:grid-cols-[1fr_380px]">
      <section class="card flex flex-col gap-3">
        <div class="flex flex-wrap items-center gap-2">
          <h3 class="m-0 text-[15px] font-bold">ملف القالب</h3>
          <span v-if="fileName" class="badge b-gray" dir="ltr">{{ fileName }}</span>
          <span class="grow" />
          <label class="p-button p-button-sm p-button-outlined p-button-secondary cursor-pointer">
            <AppIcon name="upload" :size="15" /> رفع ملف
            <input type="file" accept=".txt,text/plain" class="sr-only" @change="onFile">
          </label>
          <Button size="small" text label="مثال" @click="useSample" />
        </div>
        <Textarea v-model="text" rows="22" dir="auto" spellcheck="false" class="w-full mono-area" aria-label="نص ملف القالب" placeholder="الصق نص ملف القالب هنا، أو ارفع الملف." />
        <div class="flex flex-wrap items-center gap-2">
          <Button outlined :loading="checking" :disabled="!text.trim()" @click="dryRun"><AppIcon name="listChecks" :size="16" /> فحص تجريبي</Button>
          <Button :loading="importing" :disabled="!canImport" @click="runImport"><AppIcon name="download" :size="16" /> استيراد كمسودة</Button>
          <small v-if="!canImport && text.trim()" class="muted">يُفعَّل الاستيراد بعد فحص تجريبي ناجح للنص نفسه.</small>
        </div>
      </section>

      <div class="flex flex-col gap-4">
        <section v-if="imported" class="alert green" role="status">
          <AppIcon name="checkCircle" class="mt-1 shrink-0" />
          <div class="grow">
            <b>استُورد القالب <span class="mono" dir="ltr">{{ imported.code }}</span> مسودةً.</b>
            <div v-if="imported.warnings.length">مع {{ imported.warnings.length }} تنبيه.</div>
            <div class="mt-2 flex gap-2">
              <Button v-if="imported.versionId" size="small" label="فتح المسودة في المحرر" @click="navigateTo(`/admin/dc/templates/versions/${imported.versionId}`)" />
              <Button v-if="imported.templateId" size="small" outlined label="صفحة القالب" @click="navigateTo(`/admin/dc/templates/${imported.templateId}`)" />
            </div>
          </div>
        </section>

        <section v-if="result" class="card flex flex-col gap-3" aria-live="polite">
          <div class="flex items-center gap-2">
            <h3 class="m-0 text-[15px] font-bold">نتيجة الفحص</h3>
            <span class="badge" :class="result.ok ? 'b-green' : 'b-red'">{{ result.ok ? 'صالح للاستيراد' : `${result.errors.length} خطأ` }}</span>
            <span v-if="result.warnings.length" class="badge b-amber">{{ result.warnings.length }} تنبيه</span>
          </div>
          <p v-if="result.ok && result.code" class="m-0 text-[13px]">
            <span class="mono" dir="ltr">{{ result.code }}</span>:
            {{ result.existing ? 'قالب موجود؛ تُستبدل أقسام مسودته الأحدث، أو تُضاف له مسودة جديدة إن كان آخر إصدار منشورًا.' : 'قالب جديد يُنشأ بمسودة أولى.' }}
          </p>
          <div v-if="checkedText !== text" class="alert amber text-[12.5px]">تغيّر النص بعد الفحص. أعد الفحص.</div>
          <ul v-if="result.errors.length" class="issues" aria-label="الأخطاء">
            <li v-for="(issue, i) in result.errors" :key="`e${i}`" class="issue err">
              <span class="ln">{{ issue.line ? `سطر ${issue.line}` : 'الملف' }}</span>
              <span>{{ issue.message }}<code v-if="excerpt(issue.line)" dir="auto">{{ excerpt(issue.line) }}</code></span>
            </li>
          </ul>
          <ul v-if="result.warnings.length" class="issues" aria-label="التنبيهات">
            <li v-for="(issue, i) in result.warnings" :key="`w${i}`" class="issue warn">
              <span class="ln">{{ issue.line ? `سطر ${issue.line}` : 'الملف' }}</span>
              <span>{{ issue.message }}<code v-if="excerpt(issue.line)" dir="auto">{{ excerpt(issue.line) }}</code></span>
            </li>
          </ul>
          <p v-if="result.ok && !result.warnings.length" class="m-0 muted text-[13px]">لا أخطاء ولا تنبيهات.</p>
        </section>

        <section class="card text-[12.5px] leading-7">
          <div class="card-head"><h3>صيغة الملف باختصار</h3></div>
          <p class="m-0">قالب واحد في كل ملف نصي UTF-8 (حتى 256 كيلوبايت). يبدأ بكتلة <span class="mono">@template</span> تليها كتل <span class="mono">@section</span> بترتيب ظهورها.
            سطور الرأس بصيغة <span class="mono">key: value</span>، والسطر الذي يبدأ بـ <span class="mono">#</span> تعليق، و<span class="mono">-</span> أو القيمة الفارغة تعني «بلا».</p>
          <pre class="fmt" dir="ltr">@template
code: ENDO-RCT
kind: procedure
specialty: endodontics
procedure: ENDO-RCT
title_ar: …
title_en: …

@section
type: risks
condition: always
mandatory: yes
[ar]
…النص العربي
[en]
English text…</pre>
          <p class="m-0 mt-2">مفاتيح القالب: <span class="mono">code</span>، <span class="mono">kind</span> (procedure / general / ga / module)، <span class="mono">specialty</span> و<span class="mono">procedure</span> (برموز الكتالوج)،
            <span class="mono">title_ar</span>، <span class="mono">title_en</span>، <span class="mono">layout</span>، <span class="mono">selectable</span>.
            مفاتيح القسم: <span class="mono">type</span>، <span class="mono">condition</span>، <span class="mono">dedupe_key</span>، <span class="mono">edit_policy</span>، <span class="mono">mandatory</span> (الافتراضي no)، <span class="mono">review_on_change</span>.
            بعد <span class="mono">[ar]</span> أو <span class="mono">[en]</span> كل سطر نصٌّ حتى العلامة التالية، بصيغة المحرر.</p>
          <p class="m-0 mt-2">إعادة استيراد رمز موجود: لا يتغير النوع، ولا يُستورد إلى قالب متقاعد. إن كانت أحدث نسخة مسودة تُستبدل أقسامها، وإلا تُضاف مسودة جديدة. العنوان والتخصص والإجراء يتغيرون فقط ما دام القالب بلا نسخة منشورة.</p>
          <p class="m-0 mt-2 muted">الوصف الكامل في <span class="mono">docs/dental-consent-template-format.md</span>، وأمثلة في <span class="mono">apps/api/database/seeders/consent-templates/</span>. يُستورد القالب دائمًا مسودةً تحتاج المراجعة والنشر.</p>
        </section>
      </div>
    </div>
  </div>
</template>

<style scoped>
.mono-area :deep(textarea), .mono-area { font-family: ui-monospace, Consolas, monospace; font-size: 12.5px; line-height: 1.7; }
.issues { margin: 0; padding: 0; list-style: none; display: flex; flex-direction: column; gap: 6px; }
.issue { display: flex; gap: 10px; align-items: flex-start; padding: 8px 10px; border-radius: 10px; font-size: 12.5px; line-height: 1.8; }
.issue.err { background: var(--red-50); color: var(--red-600); }
.issue.warn { background: var(--amber-50); color: #7a4a00; }
.issue .ln { flex: none; min-width: 52px; font-weight: 700; font-variant-numeric: tabular-nums; }
.fmt { margin: 8px 0 0; padding: 8px 10px; border-radius: 8px; background: var(--bg-2); font: 12px/1.6 ui-monospace, Consolas, monospace; white-space: pre; overflow-x: auto; text-align: left; }
.issue code { display: block; margin-top: 2px; font-size: 12px; color: var(--ink-2); background: rgba(255,255,255,.6); border-radius: 6px; padding: 0 6px; unicode-bidi: plaintext; }
</style>
