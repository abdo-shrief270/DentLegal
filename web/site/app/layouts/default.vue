<script setup lang="ts">
const { company, crHolder, crNumber } = useSite()
const year = new Date().getFullYear()
const solid = ref(false)
const open = ref(false)
const route = useRoute()
watch(() => route.fullPath, () => { open.value = false })
// The header is see-through only over the dark heroes of these pages.
const overHero = computed(() => ['/', '/how-it-works'].includes(route.path.replace(/(.)\/$/, '$1')))

onMounted(() => {
  const onScroll = () => { solid.value = window.scrollY > 24 }
  onScroll()
  window.addEventListener('scroll', onScroll, { passive: true })
  onBeforeUnmount(() => window.removeEventListener('scroll', onScroll))
})

const links = [
  { to: '/how-it-works', label: 'كيف يعمل' },
  { to: '/#screens', label: 'شاشات التطبيق' },
  { to: '/#faq', label: 'الأسئلة الشائعة' },
  { to: '/support', label: 'الدعم' },
]
</script>

<template>
  <div class="min-h-screen flex flex-col bg-bg">
    <a href="#main" class="sr-only focus:not-sr-only focus:absolute focus:z-50 focus:m-2 focus:p-2 focus:bg-white">تخطَّ إلى المحتوى</a>
    <header class="site-header" :class="{ 'is-solid': solid || open || !overHero }">
      <nav class="container-page flex h-[76px] items-center justify-between" aria-label="التنقل الرئيسي">
        <BrandMark />
        <ul class="hidden items-center gap-7 text-[15px] md:flex">
          <li v-for="l in links" :key="l.to"><NuxtLink :to="l.to" class="nav-link">{{ l.label }}</NuxtLink></li>
        </ul>
        <div class="flex items-center gap-2">
          <NuxtLink to="/#download" class="btn btn-primary !py-2 !px-4 text-sm">حمّل التطبيق</NuxtLink>
          <button type="button" class="md:hidden rounded-lg p-2 text-white" :aria-expanded="open" aria-controls="mobile-nav" aria-label="القائمة" @click="open = !open">
            <svg width="24" height="24" viewBox="0 0 24 24" fill="none" stroke="currentColor" stroke-width="2" stroke-linecap="round" aria-hidden="true">
              <path v-if="!open" d="M4 7h16M4 12h16M4 17h16" /><path v-else d="M6 6l12 12M18 6L6 18" />
            </svg>
          </button>
        </div>
      </nav>
      <ul v-show="open" id="mobile-nav" class="container-page grid gap-1 pb-4 md:hidden">
        <li v-for="l in links" :key="l.to"><NuxtLink :to="l.to" class="block rounded-lg px-3 py-2 text-teal-100 no-underline hover:bg-white/10">{{ l.label }}</NuxtLink></li>
      </ul>
    </header>
    <main id="main" class="flex-1"><slot /></main>
    <footer class="bg-navy-950 text-teal-100 text-sm">
      <div class="container-page py-8 grid gap-6 sm:py-10 md:grid-cols-[1fr_auto] md:items-center">
        <div>
          <BrandMark />
          <p class="mt-3 max-w-md text-teal-100/80">الحماية القانونية لأطباء الأسنان: تحليل ذكي بمصادر نظامية، ورد يعتمده محامٍ مرخّص.</p>
        </div>
        <StoreBadges />
      </div>
      <div class="border-t border-white/10">
        <div class="container-page py-5 flex flex-col gap-3 sm:flex-row sm:items-center sm:justify-between">
          <div class="order-last sm:order-none">
            <p>© {{ year }} {{ company }}. جميع الحقوق محفوظة.</p>
            <p v-if="crNumber" data-testid="footer-cr" class="mt-1 text-teal-100/80">{{ crHolder }} · سجل تجاري رقم <bdi dir="ltr">{{ crNumber }}</bdi></p>
          </div>
          <ul class="grid grid-cols-2 gap-x-5 sm:flex sm:flex-wrap">
            <li><NuxtLink to="/how-it-works" class="footer-link">كيف يعمل</NuxtLink></li>
            <li><NuxtLink to="/privacy" class="footer-link">سياسة الخصوصية</NuxtLink></li>
            <li><NuxtLink to="/terms" class="footer-link">الشروط والأحكام</NuxtLink></li>
            <li><NuxtLink to="/support" class="footer-link">الدعم والتواصل</NuxtLink></li>
          </ul>
        </div>
      </div>
    </footer>
  </div>
</template>

<style scoped>
.nav-link { position: relative; color: var(--color-teal-100); text-decoration: none; }
.nav-link:hover { color: #fff; }
.nav-link::after { content: ''; position: absolute; inset-inline: 0; bottom: -6px; height: 2px; border-radius: 2px; background: var(--color-teal-300); transform: scaleX(0); transition: transform .25s ease; }
.nav-link:hover::after { transform: scaleX(1); }
.footer-link { display: inline-block; padding-block: 10px; color: var(--color-teal-100); }
.footer-link:hover { color: #fff; }
@media (min-width: 640px) { .footer-link { padding-block: 4px; } }
</style>
