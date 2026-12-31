# Google Play listing (`sa.dentlegal.consent`)

Draft listing for Dental Consent's own Play app, laid out like [`apps/mobile/store/google-play`](../../../mobile/store/google-play/README.md).
Texts and images are sent to Play Console by Actions → **Store listing** (below), from
[`../listing.json`](../listing.json) and the files it points to: change them here, never only in Play Console. The
app name and texts wait for the client's confirmation (plan Q-C2).

## Store listing (Arabic, default language)

- **App name:** Dental Consent
- **Short description (≤ 80):** `google_play.short_description` in [`../listing.json`](../listing.json)
- **Full description (≤ 4000):** [`full-description-ar.txt`](full-description-ar.txt)
- **App icon:** `dental-consent-icon-512.png` (512×512, from `apps/consent/assets/branding/icon.png`)
- **Feature graphic:** `feature-graphic-1024x500.png` (1024×500)
- **Phone screenshots:** `screenshot-1-preview.png`, `screenshot-2-procedures.png`, `screenshot-3-exam-sheet.png`,
  `screenshot-4-customise.png`, `screenshot-5-signing.png`, `screenshot-6-records.png` (1080×1920, in this order)
- **10" tablet screenshots:** `tablet-10-1-preview.png` … `tablet-10-6-records.png` (1600×2560, same order, the
  tablet layouts)
- All from the app's own screens on fake data (synthetic patients only), made by `node tools/store-screens.cjs consent`
  after `flutter build web --dart-define=SCREENSHOTS=true` in `apps/consent/` (see the script's header).

## Store settings

- **Category:** Medical or Business (to decide with the client; set in Play Console, the API can't). **Contact:** the
  support email (`CONTACT_EMAIL`), website `https://dent-legal.com`, both sent by **Store listing**.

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

From GitHub Actions: **Consent release** (`consent-release.yml`), the copy of DentLegal's **Mobile release** pointed
at `apps/consent/`; see [`docs/dental-consent-release.md`](../../../../docs/dental-consent-release.md). A personal developer
account may again need a closed test with at least 12 opted-in testers for 14 days before production.

## Listing from GitHub Actions

Actions → **Store listing** → app `consent`, store `google_play` (or `both`), `dry_run` on first. It sends the app
name, short and full description (language `ar`), the icon, feature graphic and phone / 10-inch tablet screenshots
(each group listed in `listing.json` replaced as a whole; groups with no files yet are skipped with a warning),
website, support email and default language, in one edit that is discarded if anything fails. It works once the app
exists in Play Console. Details: [`apps/mobile/store/google-play/README.md`](../../../mobile/store/google-play/README.md).

## Set once in Play Console (the API can't)

Create the app (default language Arabic); the first release while the app is a draft (`play_status: draft`, then
publish it once from Play Console); **App content**: content rating, target audience, app access (synthetic test
doctor account), ads, health features, financial features and the **Data safety** form (above); **Store
settings**: category and tags; and give the existing service account release and *Manage store presence*
permissions on Dental Consent.

**Secrets and variables:** the same as DentLegal's: `PLAY_SERVICE_ACCOUNT_JSON`, and `CONTACT_EMAIL` (optional).
