// v-reveal: fades and slides an element in when it scrolls into view. `v-reveal="150"` delays it by 150 ms.
// The hidden start state applies only once JavaScript runs (the `js` class set in app.vue), so the pre-rendered page
// stays readable without it; prefers-reduced-motion skips the motion in CSS.
import type { Directive } from 'vue'

export default defineNuxtPlugin((nuxtApp) => {
  let observer: IntersectionObserver | undefined
  const watch = (el: Element) => {
    observer ??= new IntersectionObserver((entries) => {
      for (const e of entries) {
        if (!e.isIntersecting) continue
        e.target.classList.add('is-in')
        observer?.unobserve(e.target)
      }
    }, { rootMargin: '0px 0px -8% 0px', threshold: 0.12 })
    observer.observe(el)
  }

  const reveal: Directive<HTMLElement, number | undefined> = {
    getSSRProps: (binding) => ({ class: 'reveal', style: binding.value ? `--d:${binding.value}ms` : undefined }),
    mounted(el, binding) {
      el.classList.add('reveal')
      if (binding.value) el.style.setProperty('--d', `${binding.value}ms`)
      if (import.meta.client) watch(el)
    },
    beforeUnmount(el) {
      observer?.unobserve(el)
    },
  }
  nuxtApp.vueApp.directive('reveal', reveal)
})
