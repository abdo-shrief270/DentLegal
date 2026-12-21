<script setup lang="ts">
import { activeGroupId, filterNav, isItemActive, type NavGroup } from '~/utils/nav'

const props = defineProps<{ groups: NavGroup[]; searchable?: boolean }>()
const route = useRoute()

const STORE_KEY = 'dl.nav.open'
const query = ref('')
const open = ref<Set<string>>(new Set())

onMounted(() => {
  try {
    const saved = JSON.parse(localStorage.getItem(STORE_KEY) ?? '[]') as string[]
    open.value = new Set([...saved, ...open.value])
  } catch { /* private mode or bad value: start closed */ }
})

function persist() {
  try { localStorage.setItem(STORE_KEY, JSON.stringify([...open.value])) } catch { /* ignore */ }
}

// The group of the page on screen always opens, on load and on every navigation.
watch(() => route.path, (path) => {
  query.value = ''
  const id = activeGroupId(props.groups, path)
  if (id && !open.value.has(id)) {
    open.value = new Set([...open.value, id])
    persist()
  }
}, { immediate: true })

function toggle(id: string) {
  const next = new Set(open.value)
  if (next.has(id)) next.delete(id)
  else next.add(id)
  open.value = next
  persist()
}

const shown = computed(() => filterNav(props.groups, query.value))
const searching = computed(() => query.value.trim() !== '')
const activeGroup = computed(() => activeGroupId(props.groups, route.path))
const isOpen = (g: NavGroup) => !g.title || searching.value || open.value.has(g.id)
</script>

<template>
  <div class="flex flex-col gap-1">
    <label v-if="searchable" class="nav-search mb-2">
      <AppIcon name="search" :size="15" />
      <input v-model="query" type="search" placeholder="ابحث في القائمة" aria-label="ابحث في القائمة" @keydown.esc="query = ''">
    </label>

    <nav aria-label="القائمة الرئيسية" class="flex flex-col gap-0.5">
      <template v-for="group in shown" :key="group.id">
        <!-- A titled group is a collapsible parent; untitled groups are plain links. -->
        <button
          v-if="group.title" type="button" class="nav-parent" :class="{ 'has-active': activeGroup === group.id }"
          :aria-expanded="isOpen(group)" :aria-controls="`nav-${group.id}`" @click="toggle(group.id)"
        >
          <AppIcon v-if="group.icon" :name="group.icon" :size="17" />
          <span class="grow text-start">{{ group.title }}</span>
          <span v-if="!isOpen(group)" class="nav-count">{{ group.items.length }}</span>
          <AppIcon name="chevD" :size="15" class="nav-chev" :class="{ 'rotate-180': isOpen(group) }" />
        </button>
        <div v-show="isOpen(group)" :id="`nav-${group.id}`" :class="group.title ? 'nav-children' : 'flex flex-col gap-0.5'">
          <NuxtLink
            v-for="item in group.items" :key="item.to" :to="item.to" class="nav-link"
            :class="{ active: isItemActive(item, route.path), child: !!group.title }"
            :aria-current="isItemActive(item, route.path) ? 'page' : undefined"
          >
            <AppIcon :name="item.icon" :size="group.title ? 16 : 18" />
            <span class="truncate">{{ item.label }}</span>
          </NuxtLink>
        </div>
      </template>
      <p v-if="searching && !shown.length" class="px-3 py-2 text-[12.5px]" style="color: #8fb3bb">لا توجد صفحة بهذا الاسم.</p>
    </nav>
  </div>
</template>

<style scoped>
.nav-search { display: flex; align-items: center; gap: 8px; padding: 8px 11px; border-radius: 11px; background: rgba(255,255,255,.06); color: #8fb3bb; }
.nav-search:focus-within { background: rgba(255,255,255,.1); box-shadow: 0 0 0 1px rgba(127,209,194,.35); }
.nav-search input { flex: 1; min-width: 0; background: transparent; border: 0; outline: 0; color: #fff; font-size: 13px; }
.nav-search input::placeholder { color: #8fb3bb; }
.nav-search input::-webkit-search-cancel-button { filter: grayscale(1) brightness(1.8); cursor: pointer; }

.nav-parent { display: flex; align-items: center; gap: 10px; width: 100%; padding: 9px 12px; margin-top: 6px; border-radius: 11px; color: #cfe0e4; font-size: 13.5px; font-weight: 600; }
.nav-parent:hover { background: rgba(255,255,255,.05); }
.nav-parent.has-active { color: #fff; }
.nav-parent.has-active .nav-count { background: rgba(22,160,138,.35); color: #fff; }
.nav-count { min-width: 20px; padding: 1px 7px; border-radius: 999px; background: rgba(255,255,255,.08); color: #8fb3bb; font-size: 11px; text-align: center; }
.nav-chev { color: #6f949d; transition: transform .15s; }

/* Children hang off a guide line on the start side, so a long group reads as one block. */
.nav-children { display: flex; flex-direction: column; gap: 2px; margin-inline-start: 20px; padding-inline-start: 10px; border-inline-start: 1px solid rgba(255,255,255,.1); }

.nav-link { position: relative; display: flex; align-items: center; gap: 10px; padding: 10px 12px; border-radius: 11px; color: #cfe0e4; font-size: 13.5px; font-weight: 500; text-decoration: none; transition: background-color .15s; }
.nav-link.child { padding: 7px 10px; font-size: 13px; }
.nav-link:hover { background: rgba(255,255,255,.05); }
.nav-link.active { background: rgba(22,160,138,.22); color: #fff; }
.nav-link.child.active::before { content: ''; position: absolute; inset-inline-start: -11px; top: 7px; bottom: 7px; width: 2px; border-radius: 2px; background: #2fc4a8; }
</style>
