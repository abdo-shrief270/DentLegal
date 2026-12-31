/** Contact details and store links from the build-time config; empty values fall back to neutral text. */
export function useSite() {
  const c = useRuntimeConfig().public
  const whatsappUrl = c.whatsapp ? `https://wa.me/${String(c.whatsapp).replace(/\D/g, '')}` : ''
  return {
    siteUrl: String(c.siteUrl).replace(/\/$/, ''),
    email: String(c.contactEmail),
    whatsappUrl,
    company: String(c.companyName),
    crHolder: String(c.crHolder),
    crNumber: String(c.crNumber),
    appStoreUrl: String(c.appStoreUrl),
    playStoreUrl: String(c.playStoreUrl),
    webAppUrl: String(c.webAppUrl),
    legalApproved: Boolean(c.legalApproved),
  }
}

/** Arabic title + description, Open Graph and canonical URL for one page. */
export function usePageMeta(title: string, description: string, path: string) {
  const { siteUrl } = useSite()
  const full = `${title} | DentLegal`
  useSeoMeta({
    title: full,
    description,
    ogTitle: full,
    ogDescription: description,
    ogType: 'website',
    ogLocale: 'ar_SA',
    ogImage: siteUrl ? `${siteUrl}/og.png` : `${useRuntimeConfig().app.baseURL}og.png`,
    twitterCard: 'summary_large_image',
  })
  useHead({ link: siteUrl ? [{ rel: 'canonical', href: `${siteUrl}${path}` }] : [] })
}

/** Top colour of an app screen capture, used for the phone frame's status bar (onboarding is the only dark one). */
export function statusBarColor(screen: string): string {
  return screen === 'onboarding' ? '#0c3341' : '#f4f6f8'
}
