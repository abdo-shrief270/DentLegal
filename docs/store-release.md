# Store releases (both apps)

A `v*` tag releases DentLegal (`sa.dentlegal.dentlegal`, `apps/mobile/`) and Dental Consent (`sa.dentlegal.consent`,
`apps/consent/`) to testers with no further clicks. The same tag deploys production (`deploy.yml`).

| Workflow | When | What |
|---|---|---|
| `store-release.yml` (**Store release**) | `v*` tag, or by hand (choose apps, platforms, track) | Calls the four release workflows below: Android → Google Play closed testing (`alpha`), iOS → TestFlight |
| `mobile-release.yml`, `consent-release.yml` | by hand, or from Store release | Signed App Bundle / APK; optional upload to a Play track |
| `mobile-ios-release.yml`, `consent-ios-release.yml` | by hand, or from Store release | Signed IPA; TestFlight, or `submit: app_store_review` to send a version to App Review |
| `store-listing.yml` (**Store listing**) | by hand | Texts, category, age rating, review information and screenshots from `<app>/store/listing.json` |
| `store-tools.yml` (**Store tools**) | on changes to `tools/store` or a `store/` folder | Tests and a dry run of both listings |

Going live stays a deliberate step: Play Console → the closed release → **Promote release** → Production, and the iOS
release workflow with `submit: app_store_review`.

**Versions.** The version name comes from each app's `pubspec.yaml` (`version: 1.2.0+…`); bump it before tagging once
the previous version is live (the App Store refuses new builds for a released version). The build number is the
minutes since 2026-01-01 UTC, so it grows across all the workflows above.

## Secrets and variables

| Name | Kind | Needed for | Status (from past runs) |
|---|---|---|---|
| `API_HOST` | `production` environment variable | all builds | set |
| `ANDROID_KEYSTORE_BASE64`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS`, `ANDROID_KEY_PASSWORD` | secrets | DentLegal Android (and Dental Consent when its own key is unset) | set |
| `CONSENT_ANDROID_KEYSTORE_BASE64`, `CONSENT_ANDROID_KEYSTORE_PASSWORD`, `CONSENT_ANDROID_KEY_ALIAS`, `CONSENT_ANDROID_KEY_PASSWORD` | secrets | Dental Consent's own upload key (all four, before its first upload) | not yet used |
| `PLAY_SERVICE_ACCOUNT_JSON` | secret | every Google Play upload | **missing or untested**: no run has uploaded to Play |
| `APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_P8` | secrets | iOS builds, signing, TestFlight, Store listing | set (DentLegal reached TestFlight) |
| `IOS_CERTIFICATE_PRIVATE_KEY` | secret | iOS signing | set |
| `ERROR_TRACKING_DSN` | secret, optional | crash reports | empty |
| `STORE_REVIEW_*` (7), `CONTACT_EMAIL` | Store listing: optional; **iOS `submit: app_store_review`: required** (contact first and last name, email, phone as `+966 …`, demo login and password; notes optional) | Store listing, App Review submission | see `docs/dental-consent-release.md` |

## One-time setup in the store accounts

### Google Play Console

1. **Both apps**: Create app → DentLegal and Dental Consent (default language Arabic, free). The package name is
   fixed by the first upload.
2. **Service account for the API** (one for both apps): Google Cloud console → a project → enable *Google Play
   Android Developer API* → IAM → Service accounts → create one → Keys → JSON. Play Console → Users and permissions →
   Invite new users → the service account's e-mail → add both apps with *Release apps to testing tracks*, *Release to
   production, exclude devices, and use Play App Signing* and *Manage store presence*. Put the whole JSON file in the
   `PLAY_SERVICE_ACCOUNT_JSON` secret.
3. **Closed testing**: Testing → Closed testing → the default track *Closed testing - Alpha* (the workflows upload to
   `alpha`) → Testers → the e-mail list with the 15 testers, in **each** app. A personal developer account needs 12
   testers opted in for 14 days on each app before Production access can be requested.
4. **App content** in each app: privacy policy, app access (a synthetic test account), ads (none), content rating,
   target audience, health features declaration, data safety, government app (no), financial features (none); and
   the category under Store settings.
5. **First upload of each app**: until an app has a published release, Play accepts only `draft` releases from the
   API. The release workflows handle this: when Play answers «Only releases with status draft may be created on
   draft app» they upload the same bundle again as a draft, so a tag still succeeds. Open the draft in Play Console
   and roll it out (the first one also enrols the app in Play App Signing). If Play refuses the API upload for a
   brand-new app, upload that run's `.aab` artifact by hand once. Once the app has a published release, a tag rolls
   out to the track with `completed` on its own.
6. **Store listing** (`app: dentlegal` and `app: consent`, store `google_play`) pushes the texts and images.

### App Store Connect

1. **Dental Consent app record**: Certificates, Identifiers & Profiles → Identifiers → register `sa.dentlegal.consent`;
   App Store Connect → Apps → New App (iOS, Arabic, that bundle ID, a new SKU). DentLegal's record already exists.
2. **TestFlight**: in each app, an internal testing group with the testers and *automatic distribution* on, so every
   uploaded build reaches them after processing. External groups need Beta App Review for the first build of a version.
3. **App Privacy** and **Pricing and Availability** once per app.
4. Export compliance is already answered in both `Info.plist` files (`ITSAppUsesNonExemptEncryption` false), so builds
   don't wait for the encryption question.
5. **Store listing** (`app: …`, store `app_store`) for the category, age rating, texts, copyright, review information
   and screenshots. An iOS release with `submit: app_store_review` does all of it itself before the build (screenshots are
   uploaded only when the files changed) and stops at once when a `STORE_REVIEW_*` value or a screenshot is missing.
6. **Not in Apple's API, so by hand once per app**: App Privacy (Publish), Pricing and Availability, and the Digital
   Services Act trader status (App Information; needed when the app is offered in an EU country). A submission blocked
   with "unfulfilled compliance requirement" points at one of these.
