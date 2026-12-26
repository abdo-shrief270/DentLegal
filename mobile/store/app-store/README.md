# App Store listing (`sa.dentlegal.dentlegal`)

The text the **Mobile iOS release** workflow sends with an App Store submission (`submit: app_store_review`):

- **Description:** shared with Google Play, [`../google-play/full-description-ar.txt`](../google-play/full-description-ar.txt) (≤ 4000).
- **Keywords (≤ 100 characters), promotional text (≤ 170), support and marketing URLs:** [`ar-SA.json`](ar-SA.json).
- **Name, subtitle, category, privacy policy URL, age rating, screenshots:** [`../listing.json`](../listing.json), sent by **Store listing** (below).
- **What's new:** the workflow's `whats_new` input. Leave it empty for the app's first App Store version (Apple
  doesn't accept it there).

## Releases (from GitHub Actions only)

Actions → **Mobile iOS release** → Run workflow, from a `v*` tag: environment `production`, `submit`
`testflight` (TestFlight only) or `app_store_review` (also submits the version for review), `release_type`
`AFTER_APPROVAL` (goes live when approved) or `MANUAL`. The version is pubspec's `1.x.y`; the build number is the
run number + 2. Secrets: see the workflow's header (App Store Connect API key, distribution key).

## Listing from GitHub Actions

Actions → **Store listing** → Run workflow: app `mobile`, store `app_store` (or `both`), `only` all / texts / images;
leave `dry_run` on first to see every call and check the limits and image sizes. From
[`../listing.json`](../listing.json) (and the text files above) it sets, on the version being prepared (it creates
one for pubspec's version when there is none):

- **Content rights:** `app_store.content_rights_declaration` (no third-party content).
- **App information:** name and subtitle (≤ 30 each), privacy policy URL `https://dent-legal.com/privacy`, primary
  category (`BUSINESS`), and the **age rating** answers (`app_store.age_rating`: Apple's 2025 questionnaire, every
  item none / no for this app). These can change only while a version is being prepared; otherwise the run warns and
  leaves them.
- **Version text (ar-SA):** description, keywords, promotional text, support and marketing URLs, and what's new
  (the `whats_new` input; ignored for the first version).
- **App Review information:** contact name, phone and email, the synthetic demo account and notes, from the
  `STORE_REVIEW_*` secrets below. Left as it is when none is set.
- **Screenshots:** the 6.9" iPhone set (`app-store/iphone-69-*.png` → `APP_IPHONE_67`) and the 13" iPad set
  (`app-store/ipad-13-*.png` → `APP_IPAD_PRO_3GEN_129`, 2064×2752, the same six screens as the app shows on an iPad,
  made by `node tools/store-screens.cjs dentlegal`), each replaced as a whole in file-name order; a set with no files
  yet is skipped with a warning.

Run it before **Mobile iOS release** with `submit: app_store_review` whenever the listing changed.

## Set once in App Store Connect

What the App Store Connect API can't do:

- The app record (Apps → New App), with the bundle ID registered first; done for DentLegal.
- **App Privacy** answers (same data as Play's Data safety, in `../google-play/README.md`). Dictation changes nothing
  there: the app does not collect audio. The microphone and Speech Recognition permissions feed iOS's own recogniser,
  on-device when the language's model is on the device; otherwise iOS may process the audio with Apple (Apple's
  service, not data we collect). Only the recognised words reach the field, as case details or a consultation question.

Also done once by hand, though the API could: **Pricing and Availability** (free, the countries).

Everything else above comes from **Store listing**; after that, each new version goes from Actions alone.

## Secrets

`APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_P8` (the same API key as the iOS
releases; it needs the App Manager or Admin role). Optional, for App Review information (contact details and
synthetic demo credentials stay in secrets, never in the repo): `STORE_REVIEW_CONTACT_FIRST_NAME`,
`STORE_REVIEW_CONTACT_LAST_NAME`, `STORE_REVIEW_CONTACT_PHONE`, `STORE_REVIEW_CONTACT_EMAIL`,
`STORE_REVIEW_DEMO_LOGIN`, `STORE_REVIEW_DEMO_PASSWORD`, `STORE_REVIEW_NOTES` (e.g. how to get the activation code).
