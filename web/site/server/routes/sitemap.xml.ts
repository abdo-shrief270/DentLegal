// Pre-rendered at build time (nitro.prerender). Needs NUXT_PUBLIC_SITE_URL; without it the sitemap lists relative paths.
export default defineEventHandler((event) => {
  const base = String(useRuntimeConfig(event).public.siteUrl).replace(/\/$/, '')
  const urls = ['/', '/how-it-works', '/privacy', '/terms', '/support']
    .map((p) => `  <url><loc>${base}${p}</loc></url>`)
    .join('\n')
  setHeader(event, 'content-type', 'application/xml; charset=utf-8')
  return `<?xml version="1.0" encoding="UTF-8"?>\n<urlset xmlns="http://www.sitemaps.org/schemas/sitemap/0.9">\n${urls}\n</urlset>\n`
})
