# App Store listing (`sa.dentlegal.dentlegal`)

The text the **Mobile iOS release** workflow sends with an App Store submission (`submit: app_store_review`):

- **Description:** shared with Google Play, [`../google-play/full-description-ar.txt`](../google-play/full-description-ar.txt) (≤ 4000).
- **Keywords (≤ 100 characters), promotional text (≤ 170), support and marketing URLs:** [`ar-SA.json`](ar-SA.json).
- **What's new:** the workflow's `whats_new` input. Leave it empty for the app's first App Store version (Apple
  doesn't accept it there).

## Releases (from GitHub Actions only)

Actions → **Mobile iOS release** → Run workflow, from a `v*` tag: environment `production`, `submit`
`testflight` (TestFlight only) or `app_store_review` (also submits the version for review), `release_type`
`AFTER_APPROVAL` (goes live when approved) or `MANUAL`. The version is pubspec's `1.x.y`; the build number is the
run number + 2. Secrets: see the workflow's header (App Store Connect API key, distribution key).

## Set once in App Store Connect (Apple's API can't)

Before the first submission only: the app's **screenshots**: the 6.9" iPhone set in this folder (`iphone-69-*.png`, 1320×2868) and the 13" iPad set (`ipad-13-1-home.png` …
`ipad-13-6-documents.png`, 2064×2752, the same six screens as the app shows on an iPad; made by
`node tools/store-screens.cjs dentlegal`), **App Privacy** answers (same data as Play's Data safety, in
`../google-play/README.md`), **age rating** questionnaire (the app has none of the listed content), **category** (Business), the **privacy policy URL** `https://dent-legal.com/privacy`, and
**App Review information** with a synthetic test dentist account (login and activation code).
After that, each new version goes from Actions alone.
