<script setup lang="ts">
// Inline word diff of a block text (utils/dcDiff.ts): removed words struck through in red, added words in green. The
// text is shown as typed (template syntax, line breaks kept) with text interpolation only.
const props = defineProps<{ before: string; after: string; lang: 'ar' | 'en' }>()
const ops = computed(() => wordDiff(props.before, props.after))
</script>

<template>
  <div class="dc-diff" :dir="lang === 'ar' ? 'rtl' : 'ltr'" :lang="lang">
    <template v-if="before || after">
      <template v-for="(o, i) in ops" :key="i">
        <del v-if="o.op === 'delete'" :title="lang === 'ar' ? 'محذوف' : 'Removed'">{{ o.text }}</del>
        <ins v-else-if="o.op === 'insert'" :title="lang === 'ar' ? 'مضاف' : 'Added'">{{ o.text }}</ins>
        <template v-else>{{ o.text }}</template>
      </template>
    </template>
    <span v-else class="faint">{{ lang === 'ar' ? 'لا يوجد نص.' : 'No text.' }}</span>
  </div>
</template>

<style scoped>
.dc-diff { white-space: pre-wrap; font-size: 13.5px; line-height: 2; color: #1c2b31; overflow-wrap: anywhere; }
.dc-diff del { background: var(--red-50); color: var(--red-600); text-decoration: line-through; text-decoration-thickness: 1px; border-radius: 3px; padding: 0 1px; }
.dc-diff ins { background: var(--green-50); color: var(--green-600); text-decoration: none; border-radius: 3px; padding: 0 1px; box-shadow: inset 0 -1.5px 0 currentColor; }
</style>
