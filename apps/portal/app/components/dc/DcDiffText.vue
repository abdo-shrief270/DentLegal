<script setup lang="ts">
import type { DcDiffOp } from '~/utils/dcDiff'

// Inline word diff of a block text: removed words struck through in red, added words in green. `ops` is the server's
// diff when it sent one, else it is computed here (utils/dcDiff.ts). The text is shown as typed (template syntax, line
// breaks kept) with text interpolation only.
const props = defineProps<{ before: string; after: string; lang: 'ar' | 'en'; ops?: DcDiffOp[] | null }>()
// The spaces and line breaks at the edges of a change stay outside its mark, so a new line isn't marked by an empty
// underline at the end of the line before it.
const parts = computed(() => (props.ops ?? wordDiff(props.before, props.after)).map((o) => {
  if (o.op === 'equal') return { op: o.op, lead: '', core: o.text, trail: '' }
  const m = /^(\s*)([\s\S]*?)(\s*)$/.exec(o.text)!
  return { op: o.op, lead: m[1]!, core: m[2]!, trail: m[3]! }
}))
</script>

<template>
  <div class="dc-diff" :dir="lang === 'ar' ? 'rtl' : 'ltr'" :lang="lang">
    <template v-if="before || after">
      <template v-for="(o, i) in parts" :key="i">{{ o.lead }}<del v-if="o.op === 'delete' && o.core" :title="lang === 'ar' ? 'محذوف' : 'Removed'">{{ o.core }}</del><ins v-else-if="o.op === 'insert' && o.core" :title="lang === 'ar' ? 'مضاف' : 'Added'">{{ o.core }}</ins><template v-else-if="o.op === 'equal'">{{ o.core }}</template>{{ o.trail }}</template>
    </template>
    <span v-else class="faint">{{ lang === 'ar' ? 'لا يوجد نص.' : 'No text.' }}</span>
  </div>
</template>

<style scoped>
.dc-diff { white-space: pre-wrap; font-size: 13.5px; line-height: 2; color: #1c2b31; overflow-wrap: anywhere; }
.dc-diff del { background: var(--red-50); color: var(--red-600); text-decoration: line-through; text-decoration-thickness: 1px; border-radius: 3px; padding: 0 1px; }
.dc-diff ins { background: var(--green-50); color: var(--green-600); text-decoration: none; border-radius: 3px; padding: 0 1px; box-shadow: inset 0 -1.5px 0 currentColor; }
</style>
