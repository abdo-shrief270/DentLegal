<script setup lang="ts">
// A phone outline around one app screen (captured from the app with synthetic demo data).
const props = defineProps<{ screen: string; alt: string; eager?: boolean }>()
const base = useRuntimeConfig().app.baseURL
</script>

<template>
  <figure class="phone">
    <span class="phone-notch" aria-hidden="true" />
    <img :src="`${base}screens/${props.screen}.webp`" :alt="props.alt" width="390" height="844" :loading="props.eager ? 'eager' : 'lazy'" decoding="async" />
  </figure>
</template>
