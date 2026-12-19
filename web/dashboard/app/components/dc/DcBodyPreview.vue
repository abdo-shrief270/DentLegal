<script setup lang="ts">
// Live preview of a section body in the template syntax (utils/dcBody.ts). Rendered from tokens with text interpolation
// only, so nothing typed in the editor is ever interpreted as HTML. Placeholders show as chips the doctor fills later.
const props = defineProps<{ text: string; lang: 'ar' | 'en' }>()
const body = computed(() => parseDcBody(props.text))
const PLACEHOLDER_LABELS: Record<string, { ar: string; en: string }> = { tooth: { ar: 'رقم السن', en: 'tooth' }, area: { ar: 'المنطقة', en: 'area' } }
const chip = (name: string) => PLACEHOLDER_LABELS[name]?.[props.lang] ?? name
</script>

<template>
  <div class="dc-preview" :dir="lang === 'ar' ? 'rtl' : 'ltr'" :lang="lang">
    <p v-if="!body.blocks.length" class="faint m-0">{{ lang === 'ar' ? 'لا يوجد نص.' : 'No text.' }}</p>
    <template v-for="(block, bi) in body.blocks" :key="bi">
      <p v-if="block.type === 'p'">
        <template v-for="(line, li) in block.lines" :key="li">
          <br v-if="li > 0">
          <template v-for="(part, pi) in line" :key="pi">
            <span v-if="part.placeholder" class="ph" :class="{ 'font-bold': part.bold }" :title="`{{${part.placeholder}}}`">{{ chip(part.placeholder) }}</span>
            <strong v-else-if="part.bold">{{ part.text }}</strong>
            <template v-else>{{ part.text }}</template>
          </template>
        </template>
      </p>
      <ul v-else>
        <li v-for="(item, ii) in block.items" :key="ii">
          <template v-for="(part, pi) in item" :key="pi">
            <span v-if="part.placeholder" class="ph" :class="{ 'font-bold': part.bold }" :title="`{{${part.placeholder}}}`">{{ chip(part.placeholder) }}</span>
            <strong v-else-if="part.bold">{{ part.text }}</strong>
            <template v-else>{{ part.text }}</template>
          </template>
        </li>
      </ul>
    </template>
  </div>
</template>

<style scoped>
.dc-preview { font-size: 13.5px; line-height: 1.95; color: #1c2b31; }
.dc-preview p { margin: 0 0 8px; }
.dc-preview p:last-child, .dc-preview ul:last-child { margin-bottom: 0; }
.dc-preview ul { margin: 0 0 8px; padding-inline-start: 20px; list-style: disc; }
.dc-preview[dir='ltr'] { font-family: "Segoe UI", system-ui, sans-serif; }
.ph { display: inline-block; padding: 0 7px; margin: 0 1px; border-radius: 6px; font-size: 12px; line-height: 1.8; background: var(--blue-50); color: var(--blue-600); border: 1px dashed #b9cdf6; }
</style>
