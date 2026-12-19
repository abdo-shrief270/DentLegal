# Google Play listing (`sa.dentlegal.consent`)

Draft listing for Dental Consent's own Play app, laid out like [`mobile/store/google-play`](../../../mobile/store/google-play/README.md).
Change the listing here first, then paste it into Play Console. The app name and texts wait for the client's
confirmation (plan Q-C2).

## Store listing (Arabic, default language)

- **App name:** Dental Consent
- **Short description (≤ 80):** إقرارات موافقة مستنيرة لعيادات الأسنان: إعداد وتوقيع المريض وحفظ PDF موثّق
- **Full description (≤ 4000):** [`full-description-ar.txt`](full-description-ar.txt)
- **App icon:** `dental-consent-icon-512.png` (512×512, from `consent/assets/branding/icon.png`)
- **Feature graphic:** `feature-graphic-1024x500.png` (1024×500)
- **Phone screenshots:** `screenshot-1-preview.png`, `screenshot-2-procedures.png`, `screenshot-3-exam-sheet.png`,
  `screenshot-4-customise.png`, `screenshot-5-signing.png`, `screenshot-6-records.png` (1080×1920, in this order)
- **10" tablet screenshots:** `tablet-10-1-preview.png` … `tablet-10-6-records.png` (1600×2560, same order, the
  tablet layouts)
- All from the app's own screens on fake data (synthetic patients only), made by `node tools/store-screens.cjs consent`
  after `flutter build web --dart-define=SCREENSHOTS=true` in `consent/` (see the script's header).

## Store settings

- **Category:** Medical or Business (to decide with the client). **Contact:** the support email, website `https://dent-legal.com`.

## App content (to confirm before the first release)

- **Privacy policy:** `https://dent-legal.com/privacy`, with the Dental Consent additions approved by the client's lawyer.
- **Ads:** none. **Financial features:** none.
- **Health features:** consent documentation for dental clinics; no diagnosis, treatment or clinical decision support.
- **Target audience:** 18 and over.
- **App access:** sign-in required with a DentLegal account; give the reviewers a synthetic test doctor account.

### Data safety (draft, from the plan)

Unlike DentLegal, this app handles identifying patient data (name, national ID, mobile, age, file number) and
signature drawings, so the form differs from DentLegal's. Collected: account data (name, phone, email); patient name
and identifiers; photos (examination sheets); handwritten signature drawings; files (consent PDFs); crash logs only
while `ERROR_TRACKING_DSN` is set. Encrypted in transit: yes. Shared with third parties: no. Fill the final table
once the features are built.

## Releases

From GitHub Actions, with a copy of the DentLegal **Mobile release** workflow pointed at `consent/` and its own upload
key and service-account access to this app. A personal developer account may again need a closed test with at least
12 opted-in testers for 14 days before production.
