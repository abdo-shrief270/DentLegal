# Dental Consent — consent app

The informed-consent app for dental clinics on the DentLegal platform (plan: [`DENTAL_CONSENT_PLAN.md`](../DENTAL_CONSENT_PLAN.md)
§9). It uses the same back end, database and user accounts as the DentLegal app in [`mobile/`](../mobile/README.md):
doctors sign in with their DentLegal account. It has its own store listings, bundle IDs and logo.

**Status: platform shell.** Flavours, signing, icons, splash, Arabic/English localisation and a placeholder home.
The features, and the shared package `packages/dl_core` (API client, session, theme, security), come next.

## Structure

- `lib/main.dart`: the app shell (Arabic by default, English switchable; right to left or left to right follows the locale).
- `lib/l10n/app_ar.arb` (template) and `app_en.arb`: strings, generated into `AppLocalizations` by `flutter pub get`
  or any build (`l10n.yaml`; the generated Dart files are not committed).
- `assets/branding/`: logo sources and exports ([README](assets/branding/README.md)). `assets/fonts/`: Tajawal (OFL).
- `store/`: App Store and Google Play listing text.

## Release builds

The build setup mirrors `mobile/` so the same GitHub Actions pipeline can be copied for it.

Two flavours (Android; `flutter run` without `--flavor` uses `staging`): `staging` (`sa.dentlegal.consent.staging`,
«Dental Consent تجريبي», installs next to production) and `prod` (`sa.dentlegal.consent`, «Dental Consent»). iOS has
no flavours, like `mobile/`: one app, `sa.dentlegal.consent`, its API chosen by `API_BASE_URL`. Always build releases
with the script; it turns fake data off and sets the API host, the `X-App-Version` from `pubspec.yaml` and the environment:

```bash
API_BASE_URL=https://api.<domain> tool/build_release.sh prod appbundle
API_BASE_URL=https://api-staging.<domain> tool/build_release.sh staging apk
API_BASE_URL=https://api.<domain> tool/build_release.sh prod web
```

`ERROR_TRACKING_DSN=…` adds crash reporting. Debug symbols go to `build/symbols/<flavor>`.

**Android upload key:** a separate key from DentLegal's (its own Play app), never in git. `android/key.properties`
(ignored by git) or, in CI, `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and
`ANDROID_KEY_PASSWORD`, exactly as in `mobile/README.md`. Without a key, release builds are signed with the debug key
so they run locally; Google Play rejects those.

**Web (consent.<domain>):** `tool/build_release.sh prod web`, served from our host (`--no-web-resources-cdn`).

## Commands

```bash
flutter pub get
flutter analyze
dart format --set-exit-if-changed lib test
flutter test
flutter run                    # staging flavour on Android
```
