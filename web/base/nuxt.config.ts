// Shared Nuxt layer for the DentLegal web apps (dashboard now, landing page later):
// brand tokens from the approved prototype, the Arabic font (Tajawal, as in the app and the site) and date helpers.
import { fileURLToPath } from 'node:url'

const here = (path: string) => fileURLToPath(new URL(path, import.meta.url))

export default defineNuxtConfig({
  css: [
    '@fontsource/tajawal/400.css',
    '@fontsource/tajawal/500.css',
    '@fontsource/tajawal/700.css',
    '@fontsource/tajawal/800.css',
    here('./app/assets/css/tokens.css'),
  ],
})
