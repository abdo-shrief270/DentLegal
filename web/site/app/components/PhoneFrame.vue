<script setup lang="ts">
// A phone outline around one app screen (captured from the app with synthetic demo data). The captures start at the
// app bar, so a status bar in the screen's own top colour sits above them and the notch never covers the title.
const props = defineProps<{ screen: string; alt: string; eager?: boolean }>()
const base = useRuntimeConfig().app.baseURL
</script>

<template>
  <figure class="phone">
    <div class="phone-screen" :style="{ '--bar': statusBarColor(props.screen) }">
      <span class="phone-notch" aria-hidden="true" />
      <div class="phone-viewport">
        <img :src="`${base}screens/${props.screen}.webp`" :alt="props.alt" width="390" height="844" :loading="props.eager ? 'eager' : 'lazy'" decoding="async" />
      </div>
    </div>
  </figure>
</template>
