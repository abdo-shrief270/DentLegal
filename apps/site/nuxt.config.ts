import tailwindcss from '@tailwindcss/vite'

// The preview serves the site under /site/ (NUXT_APP_BASE_URL); production at the domain root.
const base = process.env.NUXT_APP_BASE_URL ?? '/'

// DentLegal marketing site (PROJECT1_PLAN.md §7.3, S9.7): every route pre-rendered to static HTML (`nuxi generate`),
// served by Caddy at <domain>. No tracking, no cookies, no forms that collect personal data.
export default defineNuxtConfig({
  extends: ['../../packages/web-base'],
  compatibilityDate: '2026-11-01',
  devtools: { enabled: false },
  css: ['~/assets/css/main.css'],
  vite: { plugins: [tailwindcss()] },
  features: { inlineStyles: true },
  experimental: { payloadExtraction: false },
  nitro: {
    prerender: { routes: ['/', '/how-it-works', '/privacy', '/terms', '/support', '/sitemap.xml'], crawlLinks: true, failOnError: true },
  },
  app: {
    head: {
      htmlAttrs: { lang: 'ar', dir: 'rtl' },
      link: [{ rel: 'icon', type: 'image/svg+xml', href: `${base}favicon.svg` }],
      meta: [{ name: 'theme-color', content: '#0a2e3b' }],
    },
  },
  runtimeConfig: {
    public: {
      // Set at build time (NUXT_PUBLIC_*). Empty values hide the link and show a neutral fallback.
      siteUrl: '',
      contactEmail: '',
      whatsapp: '', // international digits only, e.g. 9665XXXXXXXX
      companyName: 'DentLegal',
      // Commercial registration shown in the footer, as Saudi e-commerce rules require.
      crHolder: 'رصد الحدث',
      crNumber: '7054159871',
      appStoreUrl: '', // badges appear once the apps are live (§7.3)
      playStoreUrl: '',
      // The dentist app in the browser (app.<domain>); shown next to the store badges while set.
      webAppUrl: '',
      // false until the client's lawyer approves the privacy notice and terms (S9.2); shows a notice on those pages.
      legalApproved: false,
    },
  },
  typescript: { strict: true },
})
