<script setup lang="ts">
// «ليست لديك صلاحية»: a page the signed-in admin's role does not open (auth.global.ts). The API refuses the same
// requests with 403 whatever the dashboard shows.
definePageMeta({ layout: 'panel' })
useHead({ title: 'ليست لديك صلاحية — DentLegal' })

const auth = useAuthStore()
const route = useRoute()
const from = computed(() => (typeof route.query.from === 'string' ? route.query.from : null))
const roleLabel = computed(() => auth.user?.subtitle ?? '')
</script>

<template>
  <div>
    <PanelTopbar title="ليست لديك صلاحية" crumb="لوحة الإدارة" />
    <div class="flex flex-col items-center gap-4 p-10 text-center">
      <span class="flex h-16 w-16 items-center justify-center rounded-full" style="background: var(--bg)"><AppIcon name="lock" :size="30" /></span>
      <h2 class="m-0 text-[20px] font-bold">هذه الصفحة غير متاحة لدورك</h2>
      <p class="m-0 max-w-md muted">
        دورك الحالي<span v-if="roleLabel"> «{{ roleLabel }}»</span> لا يشمل هذه الصفحة<span v-if="from"> (<span class="mono" dir="ltr">{{ from }}</span>)</span>.
        إذا كنت تحتاجها في عملك فاطلب من المشرف العام تغيير دورك.
      </p>
      <NuxtLink :to="auth.homePath"><Button label="العودة إلى الصفحة الرئيسية" /></NuxtLink>
    </div>
  </div>
</template>
