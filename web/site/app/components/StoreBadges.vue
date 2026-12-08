<script setup lang="ts">
// App Store and Google Play badges. The links come from NUXT_PUBLIC_APP_STORE_URL / NUXT_PUBLIC_PLAY_STORE_URL; a store
// whose link isn't set yet shows its badge without a link. The browser badge (NUXT_PUBLIC_WEB_APP_URL) opens the dentist
// app on the web, which works before the store apps are approved.
const props = defineProps<{ light?: boolean }>()
const { appStoreUrl, playStoreUrl, webAppUrl } = useSite()
const stores = computed(() => [
  { key: 'ios', url: appStoreUrl, top: 'حمّله من', name: 'App Store' },
  { key: 'android', url: playStoreUrl, top: 'احصل عليه من', name: 'Google Play' },
])
</script>

<template>
  <div class="store-badges" :class="{ 'badges-light': props.light }">
    <component :is="s.url ? 'a' : 'span'" v-for="s in stores" :key="s.key" :href="s.url || undefined" class="store-badge"
      :class="{ 'is-pending': !s.url }" :rel="s.url ? 'noopener' : undefined" :data-store="s.key"
      :aria-label="s.url ? `${s.top} ${s.name}` : `${s.name}: الرابط قريبًا`">
      <svg v-if="s.key === 'ios'" class="h-7 w-7 shrink-0" viewBox="0 0 24 24" fill="currentColor" aria-hidden="true">
        <path d="M16.37 12.6c-.02-2.2 1.8-3.26 1.88-3.31-1.03-1.5-2.62-1.7-3.18-1.72-1.35-.14-2.64.8-3.33.8-.69 0-1.74-.78-2.86-.76-1.47.02-2.83.86-3.59 2.17-1.53 2.66-.39 6.6 1.1 8.75.73 1.05 1.6 2.24 2.73 2.2 1.1-.05 1.51-.71 2.84-.71 1.32 0 1.7.71 2.86.69 1.18-.02 1.93-1.07 2.65-2.13.84-1.22 1.18-2.4 1.2-2.46-.03-.01-2.3-.88-2.3-3.52zM14.2 6.13c.6-.73 1.01-1.75.9-2.76-.87.04-1.92.58-2.54 1.3-.56.64-1.05 1.67-.92 2.66.97.08 1.96-.49 2.56-1.2z" />
      </svg>
      <svg v-else class="h-7 w-7 shrink-0" viewBox="0 0 24 24" aria-hidden="true">
        <path fill="#00d7fe" d="M3.6 2.3 13.4 12l-9.8 9.7c-.35-.2-.6-.6-.6-1.1V3.4c0-.5.25-.9.6-1.1z" />
        <path fill="#ffce00" d="m16.8 8.6 3.4 1.95c1.05.6 1.05 2.3 0 2.9l-3.4 1.95L13.4 12z" />
        <path fill="#ff3a44" d="M3.6 21.7 13.4 12l3.4 3.4-11.5 6.6c-.6.35-1.2.2-1.7-.3z" />
        <path fill="#00f076" d="M3.6 2.3c.5-.5 1.1-.65 1.7-.3l11.5 6.6-3.4 3.4z" />
      </svg>
      <span class="flex flex-col leading-tight text-start">
        <span class="text-xs opacity-80">{{ s.url ? s.top : 'قريبًا على' }}</span>
        <span class="store-name text-lg font-bold whitespace-nowrap" dir="ltr">{{ s.name }}</span>
      </span>
    </component>
    <a v-if="webAppUrl" :href="webAppUrl" class="store-badge web-badge" data-store="web" aria-label="استخدم DentLegal من المتصفح">
      <svg class="h-7 w-7 shrink-0" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="1.8" stroke-linecap="round" aria-hidden="true">
        <circle cx="12" cy="12" r="9" /><path d="M3 12h18M12 3c2.5 2.6 3.8 5.6 3.8 9s-1.3 6.4-3.8 9c-2.5-2.6-3.8-5.6-3.8-9S9.5 5.6 12 3z" />
      </svg>
      <span class="flex flex-col leading-tight text-start">
        <span class="text-xs opacity-80">أو استخدمه الآن من</span>
        <span class="store-name text-lg font-bold whitespace-nowrap">المتصفح</span>
      </span>
    </a>
  </div>
</template>
