<script setup lang="ts">
// Marks the page as scripted before it paints, so scroll-reveal hides content only when it can also show it again.
// The inline script is allowed by its hash in the CSP (scripts/csp.mjs).
useHead({ script: [{ innerHTML: "document.documentElement.classList.add('js')" }] })
</script>

<template>
  <NuxtLayout><NuxtPage /></NuxtLayout>
</template>
