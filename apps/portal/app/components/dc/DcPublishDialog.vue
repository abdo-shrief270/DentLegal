<script setup lang="ts">
import type { DcPublishInput, DcVersion } from '~/types/dc'
import { ApiError } from '~/types/client'

// Publishing a template version (DENTAL_CONSENT_PLAN.md §6.6 step 5): both reviewers' names and the approval date are
// required, and the published version can never be changed again.
const visible = defineModel<boolean>('visible', { required: true })
const props = defineProps<{ version: DcVersion; templateTitle: string; warningCount: number }>()
const emit = defineEmits<{ published: [version: DcVersion] }>()

const api = useApi()
const toast = useToast()
const form = reactive({ clinicalReviewer: '', legalReviewer: '', approvedOn: null as Date | null })
const attempted = ref(false)
const serverErrors = ref<Partial<Record<keyof DcPublishInput, string>>>({})
const publishing = ref(false)
const maxDate = new Date()

const input = computed<DcPublishInput>(() => ({ clinicalReviewer: form.clinicalReviewer, legalReviewer: form.legalReviewer, approvedOn: form.approvedOn ? localIsoDate(form.approvedOn) : '' }))
const errors = computed(() => ({ ...validatePublish(input.value, localIsoDate(new Date())), ...serverErrors.value }))
const shown = (field: keyof DcPublishInput) => (attempted.value ? errors.value[field] : undefined)

watch(visible, (open) => {
  if (open) { Object.assign(form, { clinicalReviewer: '', legalReviewer: '', approvedOn: null }); attempted.value = false; serverErrors.value = {} }
})
watch(() => ({ ...form }), () => { serverErrors.value = {} })

async function publish() {
  attempted.value = true
  if (Object.keys(errors.value).length) return
  publishing.value = true
  try {
    const published = await api.dc.publishVersion(props.version.id, { ...input.value, clinicalReviewer: input.value.clinicalReviewer.trim(), legalReviewer: input.value.legalReviewer.trim() })
    visible.value = false
    toast.add({ severity: 'success', summary: `نُشر الإصدار ${published.versionNo}`, detail: 'أصبح الإصدار الحالي للقالب، وأُرشف الإصدار السابق.', life: 3500 })
    emit('published', published)
  } catch (e) {
    // 422 publish_requires_reviewers names the missing fields; 422 validation_failed carries messages per field.
    const camel = (k: string) => k.replace(/_([a-z])/g, (_, c: string) => c.toUpperCase()) as keyof DcPublishInput
    if (e instanceof ApiError && Array.isArray(e.details.missing)) {
      serverErrors.value = Object.fromEntries((e.details.missing as string[]).map((k) => [camel(k), 'هذا الحقل مطلوب للنشر.']))
    } else if (e instanceof ApiError && e.details.fields) {
      serverErrors.value = Object.fromEntries(Object.entries(e.details.fields as Record<string, string | string[]>).map(([k, v]) => [camel(k), Array.isArray(v) ? v[0] : v]))
    }
    toast.add({ severity: 'error', summary: errorMessage(e), life: 4000 })
  } finally {
    publishing.value = false
  }
}
</script>

<template>
  <Dialog v-model:visible="visible" modal :header="`نشر الإصدار ${version.versionNo}`" :style="{ width: '34rem' }" :breakpoints="{ '640px': '95vw' }">
    <form class="flex flex-col gap-3" novalidate @submit.prevent="publish">
      <div class="alert red"><AppIcon name="lock" class="mt-1 shrink-0" />
        <div><b>لا يمكن تعديل الإصدار بعد نشره.</b> يصبح الإصدار الحالي لقالب «{{ templateTitle }}» ويُؤرشف الإصدار المنشور قبله.
          أي تغيير لاحق يكون في مسودة جديدة تُراجع وتُنشر من جديد. الإقرارات الموقعة لا تتأثر.</div>
      </div>
      <div v-if="warningCount" class="alert amber"><AppIcon name="alert" class="mt-1 shrink-0" />
        <div>في المسودة {{ warningCount }} تنبيه لم يُعالج. راجعها قبل النشر إن لم تكن مقصودة.</div>
      </div>
      <div class="field"><label for="dc-pub-clinical">اسم المراجع السريري</label>
        <InputText id="dc-pub-clinical" v-model="form.clinicalReviewer" :invalid="!!shown('clinicalReviewer')" maxlength="120" aria-describedby="dc-pub-clinical-err" />
        <small v-if="shown('clinicalReviewer')" id="dc-pub-clinical-err" class="danger">{{ shown('clinicalReviewer') }}</small></div>
      <div class="field"><label for="dc-pub-legal">اسم المراجع القانوني</label>
        <InputText id="dc-pub-legal" v-model="form.legalReviewer" :invalid="!!shown('legalReviewer')" maxlength="120" aria-describedby="dc-pub-legal-err" />
        <small v-if="shown('legalReviewer')" id="dc-pub-legal-err" class="danger">{{ shown('legalReviewer') }}</small></div>
      <div class="field"><label for="dc-pub-date">تاريخ الاعتماد</label>
        <DatePicker v-model="form.approvedOn" input-id="dc-pub-date" date-format="yy-mm-dd" show-icon :max-date="maxDate" :invalid="!!shown('approvedOn')" />
        <small v-if="shown('approvedOn')" class="danger">{{ shown('approvedOn') }}</small></div>
      <div class="flex justify-end gap-2 pt-2">
        <Button type="button" severity="secondary" outlined label="إلغاء" @click="visible = false" />
        <Button type="submit" label="نشر نهائي" :loading="publishing" />
      </div>
    </form>
  </Dialog>
</template>

<style scoped>
.field { display: grid; gap: 6px; }
.field > label { font-size: 13px; font-weight: 600; }
</style>
