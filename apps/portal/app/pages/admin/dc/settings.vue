<script setup lang="ts">
import type { DcOversightSettings } from '~/types/dcOversight'

definePageMeta({ layout: 'panel' })
useHead({ title: 'إعدادات الإقرارات — DentLegal' })

// What Dental Consent runs with (docs/dental-consent-api.md §12.5). Read-only: these change with a release, not here.
const api = useApi()
const toast = useToast()
const settings = ref<DcOversightSettings | null>(null)
const loading = ref(false)

async function load() {
  loading.value = true
  try {
    settings.value = await api.dcOversight.settings()
  } catch (e) {
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    loading.value = false
  }
}
onMounted(load)

const providerName = (id: string) => (id === 'none' ? 'لا يوجد' : id)
</script>

<template>
  <div>
    <PanelTopbar title="إعدادات الإقرارات" crumb="لوحة الإدارة / الإقرارات">
      <template #actions>
        <MockDataBadge />
        <span class="badge b-gray"><AppIcon name="lock" :size="13" /> للعرض فقط</span>
      </template>
    </PanelTopbar>

    <div v-if="!settings" class="flex justify-center py-16"><ProgressSpinner v-if="loading" style="width: 40px; height: 40px" /><Button v-else size="small" label="إعادة المحاولة" @click="load" /></div>
    <div v-else class="grid gap-4 p-6 xl:grid-cols-2">
      <section class="card xl:col-span-2">
        <div class="card-head">
          <h3>مزوّد التوقيع الرقمي</h3>
          <span class="badge" :class="settings.signatureProvider.configured ? 'b-green' : 'b-gray'">{{ settings.signatureProvider.configured ? 'مُعَدّ' : 'غير مُعَدّ' }}</span>
        </div>
        <dl class="kv">
          <dt>المزوّد</dt><dd>{{ providerName(settings.signatureProvider.id) }} <span class="mono faint">({{ settings.signatureProvider.id }})</span></dd>
          <dt>طريقة التوقيع المستخدمة</dt><dd>توقيع مرسوم بيد المريض على الشاشة، يتبعه تأكيد صريح للموافقة.</dd>
        </dl>
        <div class="alert blue mt-3"><AppIcon name="info" class="mt-1 shrink-0" />
          <div>
            الإقرار يُوقَّع برسم التوقيع ثم الضغط على تأكيد صريح، ويُحفظ مع وقت التأكيد وبصمة المستند وسجل أحداث متسلسل.
            <strong>هذا ليس توقيعًا رقميًا معتمدًا</strong> (لا شهادة ولا جهة توثيق)، ولذلك لا تستخدم المستندات عبارة «توقيع رقمي».
            ربط مزوّد معتمد خطوة لاحقة تحتاج قرارًا وتعاقدًا.
          </div>
        </div>
      </section>

      <section class="card">
        <div class="card-head">
          <h3>خدمة المستندات (docgen)</h3>
          <span class="badge" :class="settings.docgen.reachable ? (settings.docgen.status === 'degraded' ? 'b-amber' : 'b-green') : 'b-red'">
            {{ settings.docgen.reachable ? (settings.docgen.status === 'degraded' ? 'متاحة جزئيًا' : 'متاحة') : 'لا تستجيب' }}
          </span>
        </div>
        <dl class="kv">
          <dt>الدور</dt><dd>قراءة ورقة الفحص آليًا، وتحويل الإقرار الموقَّع إلى PDF.</dd>
          <dt>الإصدار</dt><dd><span v-if="settings.docgen.version" class="mono">{{ settings.docgen.version }}</span><span v-else class="faint">غير مُعلَن</span></dd>
          <dt>القراءة الآلية</dt><dd><span v-if="settings.docgen.components.tesseract" class="mono">Tesseract {{ settings.docgen.components.tesseract }}</span><span v-else class="faint">—</span></dd>
          <dt>إنشاء PDF</dt><dd><span v-if="settings.docgen.components.weasyprint" class="mono">WeasyPrint {{ settings.docgen.components.weasyprint }}</span><span v-else class="faint">—</span></dd>
        </dl>
        <div v-if="!settings.docgen.reachable" class="alert red mt-3"><AppIcon name="alert" class="mt-1 shrink-0" />
          <div>لم تُجب الخدمة خلال ثانيتين. اعتماد الإقرارات وقراءة أوراق الفحص يتوقفان حتى تعود؛ الإقرارات الموقعة محفوظة ولا تتأثر.</div>
        </div>
        <div class="mt-3 flex justify-end"><Button size="small" severity="secondary" outlined :loading="loading" @click="load"><AppIcon name="refresh" :size="16" /> إعادة الفحص</Button></div>
      </section>

      <section class="card">
        <div class="card-head"><h3>مدة الحفظ</h3></div>
        <dl class="kv">
          <dt>أوراق الفحص</dt>
          <dd><span class="badge b-teal">{{ settings.retention.examSheet === 'indefinite' ? 'بلا حد زمني' : settings.retention.examSheet }}</span></dd>
          <dt>الإقرارات الموقعة</dt><dd>تُحفظ ولا تُعدَّل؛ السحب أو التصحيح يضيف سجلًا جديدًا ولا يمحو القديم.</dd>
        </dl>
        <p class="m-0 mt-3 text-[13px] muted">تبقى ورقة الفحص ما دام الإقرار المرتبط بها محفوظًا، لأنها جزء من دليل التعرف على المريض. لا يوجد حذف تلقائي لها.</p>
      </section>
    </div>
  </div>
</template>

<style scoped>
.kv { display: grid; grid-template-columns: minmax(120px, max-content) 1fr; gap: 8px 16px; margin: 0; font-size: 13.5px; }
.kv dt { color: var(--muted); font-weight: 600; }
.kv dd { margin: 0; }
</style>
