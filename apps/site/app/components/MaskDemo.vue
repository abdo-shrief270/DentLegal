<script setup lang="ts">
// Shows patient identifiers being replaced by placeholders before any AI analysis. The sample is invented.
const parts = [
  { text: 'راجعت المريضة ' },
  { text: 'نورة سالم الحربي', mask: '[مريض-1]' },
  { text: ' (هوية ' },
  { text: '1098765432', mask: '[هوية-1]' },
  { text: '، جوال ' },
  { text: '0500000000', mask: '[جوال-1]' },
  { text: ') بعد علاج عصب الضرس 36، وتفيد الشكوى بألم مستمر بعد العلاج.' },
] as const
</script>

<template>
  <div class="mask-demo" aria-label="مثال: ترميز بيانات المريض قبل التحليل">
    <div class="flex items-center gap-2 text-xs font-semibold text-teal-700">
      <span class="mask-dot" aria-hidden="true" /> ترميز تلقائي قبل التحليل
    </div>
    <p class="mt-3 leading-loose text-ink-2">
      <template v-for="(p, i) in parts" :key="i">
        <span v-if="'mask' in p" class="mask-pair"><span class="mask-raw">{{ p.text }}</span><span class="mask-token" dir="ltr">{{ p.mask }}</span></span>
        <template v-else>{{ p.text }}</template>
      </template>
    </p>
  </div>
</template>
