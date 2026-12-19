# Dental Consent: CI, store releases and web hosting

Dental Consent (`consent/`, plan in [`DENTAL_CONSENT_PLAN.md`](../DENTAL_CONSENT_PLAN.md)) ships through the same
pipeline as the DentLegal app (`mobile/`), in this repository, with the same GitHub secrets and variables. Each
workflow below is a copy of its DentLegal counterpart with the app folder, bundle ID and artifact names changed.

| Workflow | DentLegal counterpart | What it does |
|---|---|---|
| `consent.yml` (**Consent**) | `mobile.yml` | Format, analyze and test `consent/` and the shared package `packages/dl_core` on every change to them |
| `consent-android.yml` (**Consent Android build**) | `mobile-android.yml` | Release build check (prod App Bundle + staging APK, debug-signed) when the Android setup, dependencies, `lib/main.dart` or the build script change; weekly; by hand |
| `consent-release.yml` (**Consent release**) | `mobile-release.yml` | By hand: signed App Bundle / APK, optional upload to a Google Play track for `sa.dentlegal.consent` |
| `consent-ios-release.yml` (**Consent iOS release**) | `mobile-ios-release.yml` | By hand: signed IPA, TestFlight upload, or App Store review submission for `sa.dentlegal.consent` |
| `store-listing.yml` (**Store listing**) | the same workflow, `app: consent` | By hand: pushes the Play and App Store listings (texts, category, age rating, review information, screenshots) from `consent/store/listing.json`; dry run by default |
| `store-tools.yml` (**Store tools**) | the same workflow | Lint and tests of `tools/store`, and a dry run of both apps' listings, on changes to a `store/` folder |
| `deploy-env.yml` (via **Deploy**) | — | Also builds the consent web app and serves it at `consent.<SITE_HOST>` (staging on `main`, production on a `v*` tag, as before) |
| `preview.yml` (**UI preview**) | — | Also builds the consent web app with fake data at `https://<PREVIEW_HOST>/consent/` |

`mobile.yml` also runs on changes to `packages/`, since the DentLegal app depends on `packages/dl_core` too;
`mobile-android.yml` and `consent-android.yml` run when a package's `pubspec.yaml` changes.

## What the workflows expect from `consent/`

- `consent/tool/build_release.sh <staging|prod> <appbundle|apk|ipa|web>`, the same interface as
  `mobile/tool/build_release.sh`: needs an `https://` `API_BASE_URL`; reads `BUILD_NUMBER`, `ERROR_TRACKING_DSN`,
  `ANDROID_KEYSTORE_*` and `EXPORT_OPTIONS_PLIST` the same way. Android flavors `staging` and `prod`; iOS has none.
- Outputs: `build/app/outputs/bundle/<flavor>Release/app-<flavor>-release.aab`,
  `build/app/outputs/flutter-apk/app-<flavor>-release.apk`, `build/ios/ipa/*.ipa`, `build/web`, debug symbols in
  `build/symbols/<flavor>`.
- `pubspec.yaml` with a `version: x.y.z+n` line; `lib/` and `test/` formatted with `dart format`.
- `ios/Runner.xcodeproj` with bundle ID `sa.dentlegal.consent`; Android `applicationId` `sa.dentlegal.consent` for `prod`.
- Store text: `consent/store/app-store/ar-SA.json` (App Store localization: keywords, URLs, …) and
  `consent/store/google-play/full-description-ar.txt` (description, shared by both stores), as in `mobile/store/`.
- Store listing: `consent/store/listing.json` (names, short description, subtitle, category, privacy URL, age rating,
  image file patterns), read by **Store listing** (`tools/store`).
- A plain `flutter build web` (no defines) runs on fake data, for the preview.
- `packages/dl_core` has its own `pubspec.yaml`, `lib/` and `test/`.

## Secrets and variables

Nothing new is required. The Dental Consent workflows read the same values as DentLegal's:

| Name | Kind | Used by | Note |
|---|---|---|---|
| `API_HOST` | environment variable | all builds | the same API serves both apps |
| `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | secrets | Consent release | one upload key can sign several apps; Play App Signing keeps a separate signing key per app |
| `PLAY_SERVICE_ACCOUNT_JSON` | secret | Consent release (upload) | the same service account, given access to the new app (below) |
| `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_P8` | secrets | Consent iOS release | the API key is team-wide |
| `IOS_CERTIFICATE_PRIVATE_KEY` | secret | Consent iOS release | reuses DentLegal's Apple Distribution certificate (a team has only a few); only a new profile is made |
| `ERROR_TRACKING_DSN` | secret, optional | all builds | crash reporting |
| `CONTACT_EMAIL` | `production` environment variable, optional | Store listing | the Play listing's support email (the deploy's variable) |
| `STORE_REVIEW_CONTACT_FIRST_NAME`, `STORE_REVIEW_CONTACT_LAST_NAME`, `STORE_REVIEW_CONTACT_PHONE`, `STORE_REVIEW_CONTACT_EMAIL`, `STORE_REVIEW_DEMO_LOGIN`, `STORE_REVIEW_DEMO_PASSWORD`, `STORE_REVIEW_NOTES` | secrets, optional | Store listing | App Review information (contact, synthetic demo account, notes); shared by both apps, left unchanged in App Store Connect when unset |
| `CONSENT_WEB_HOST` | environment variable, optional | Deploy | default `consent.<SITE_HOST>` |

**Optional:** to give Dental Consent its own Android upload key instead of sharing DentLegal's, set all four of
`CONSENT_ANDROID_KEYSTORE_BASE64`, `CONSENT_ANDROID_KEYSTORE_PASSWORD`, `CONSENT_ANDROID_KEY_ALIAS` and
`CONSENT_ANDROID_KEY_PASSWORD`. Each falls back to the shared secret when unset. A separate key limits what a leaked
key can affect; it must be chosen before the first upload, since Play then expects that key (a reset goes through
Play support).

## One-time steps for the owner

1. **Google Play:** Play Console → Create app «Dental Consent» (default language Arabic), package
   `sa.dentlegal.consent` (set by the first uploaded bundle), enrol in Play App Signing. Users and permissions → the
   existing service account (`PLAY_SERVICE_ACCOUNT_JSON`) → add the new app with the same release permissions as
   DentLegal, plus *Manage store presence*. Then fill in what the API can't: **App content** (content rating, target
   audience, app access with a synthetic test account, ads, health and financial features, Data safety) and the
   **category**. While the app is a draft, run **Consent release** with `play_track: internal` and `play_status:
   draft`, then publish that release once from Play Console (or upload the first `.aab` from the run's artifact by hand
   if Play refuses the API upload for a new app). After that, `completed` works. The listing itself (name, texts,
   icon, feature graphic, screenshots, website, support email) comes from **Store listing** (`app: consent`, store
   `google_play`). A personal developer account needs a closed test with 12 testers for 14 days before production,
   as for DentLegal.
2. **App Store Connect:** Certificates, Identifiers & Profiles → register the bundle ID `sa.dentlegal.consent` (the
   first **Consent iOS release** run can also create it, but the app record needs it first). App Store Connect → Apps
   → New App: iOS, name «Dental Consent» (or the client's chosen name), primary language Arabic, that bundle ID, a new
   SKU. Fill in **App Privacy** and **Pricing and Availability** once. Then run **Store listing** (`app: consent`,
   store `app_store`) for the category, name and subtitle, privacy URL, age rating, version text, App Review
   information (`STORE_REVIEW_*` secrets) and screenshots, and **Consent iOS release** with `upload: true`.
3. **DNS:** an A (and AAAA) record for `consent.dent-legal.com` (and the staging equivalent, `consent.<staging
   SITE_HOST>`) pointing at the VPS, DNS-only. On the shared host, add `consent.dent-legal.com` to the other app's edge
   Caddyfile line that forwards the DentLegal hosts (`infra/prod/README.md`, "Shared host") and reload that edge.
4. **First deploy:** the next `Deploy` run writes `CONSENT_WEB_HOST` into the server's `.env`; Caddy gets the
   certificate on first start (standalone mode).
5. **Back end:** the API container receives `CONSENT_WEB_URL` (`infra/prod/compose.yaml`); `backend/config/cors.php`
   must list it next to `DENTIST_WEB_URL`, or the browser blocks the consent web app's API calls.
