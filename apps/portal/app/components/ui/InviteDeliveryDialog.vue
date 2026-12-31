<script setup lang="ts">
import type { InviteDelivery } from '~/types/api'

// Shows a new activation code (dentists) or one-time link (lawyers) once: only its hash is stored, so it can't be
// shown again. There is no SMS or email provider, so the admin sends it by hand (WhatsApp).
const props = defineProps<{ delivery: InviteDelivery | null; name: string }>()
const emit = defineEmits<{ close: [] }>()
const toast = useToast()

const text = computed(() => props.delivery?.inviteMessage
  ?? (props.delivery?.inviteUrl ? `مرحبًا ${props.name}،\nتمت دعوتك إلى لوحة DentLegal. افتح الرابط لتعيين كلمة المرور وتفعيل التحقق بخطوتين (صالح 7 أيام ولمرة واحدة):\n${props.delivery.inviteUrl}` : ''))
const whatsapp = computed(() => `https://wa.me/?text=${encodeURIComponent(text.value)}`)

async function copy(value: string, what: string) {
  try {
    await navigator.clipboard.writeText(value)
    toast.add({ severity: 'success', summary: `نُسخ ${what}`, life: 2000 })
  } catch {
    toast.add({ severity: 'warn', summary: 'تعذّر النسخ تلقائيًا. حدّد النص وانسخه يدويًا.', life: 4000 })
  }
}
</script>

<template>
  <Dialog :visible="!!delivery" modal :header="delivery?.inviteCode ? 'رمز التفعيل' : 'رابط الدعوة'" :style="{ width: '520px' }" @update:visible="(v: boolean) => { if (!v) emit('close') }">
    <div v-if="delivery" class="flex flex-col gap-3">
      <div class="alert amber"><AppIcon name="alert" /><div>يظهر مرة واحدة فقط. أرسله الآن إلى <b>{{ name }}</b> عبر واتساب أو انسخه، ولا تشاركه مع غيره.</div></div>

      <div v-if="delivery.inviteCode" class="flex items-center justify-between gap-3 rounded-lg border border-line p-3">
        <span class="mono text-2xl font-bold tracking-widest" dir="ltr" data-testid="invite-code">{{ delivery.inviteCode }}</span>
        <Button size="small" severity="secondary" outlined class="shrink-0 whitespace-nowrap" label="نسخ الرمز" @click="copy(delivery.inviteCode, 'الرمز')" />
      </div>
      <div v-else-if="delivery.inviteUrl" class="flex items-center justify-between gap-3 rounded-lg border border-line p-3">
        <span class="mono break-all text-xs" dir="ltr" data-testid="invite-url">{{ delivery.inviteUrl }}</span>
        <Button size="small" severity="secondary" outlined class="shrink-0 whitespace-nowrap" label="نسخ الرابط" @click="copy(delivery.inviteUrl, 'الرابط')" />
      </div>

      <label class="text-[13px] font-semibold" for="invite-text">الرسالة الجاهزة</label>
      <Textarea id="invite-text" :model-value="text" readonly auto-resize rows="5" class="w-full text-[13px]" />
    </div>
    <template #footer>
      <Button severity="secondary" text label="تم" @click="emit('close')" />
      <Button severity="secondary" outlined label="نسخ الرسالة" @click="copy(text, 'الرسالة')" />
      <a :href="whatsapp" target="_blank" rel="noopener noreferrer" class="p-button p-component no-underline" style="background: #1fa855; border-color: #1fa855">
        <AppIcon name="chats" :size="16" /> إرسال عبر واتساب
      </a>
    </template>
  </Dialog>
</template>
