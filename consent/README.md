# Dental Consent — consent app

The informed-consent app for dental clinics on the DentLegal platform (plan: [`DENTAL_CONSENT_PLAN.md`](../DENTAL_CONSENT_PLAN.md)
§9). It uses the same back end, database and user accounts as the DentLegal app in [`mobile/`](../mobile/README.md):
doctors sign in with their DentLegal account. It has its own store listings, bundle IDs and logo. Without
`MOCK_DATA=false` it runs on fake data (synthetic, no network), as the CI web preview does.

**Status: app foundation (plan step C1), patients (C2.1, app side) and the read-only template library.** Sign-in with
the DentLegal account, the subscription (entitlement) gate, the app shell and settings; patient search, the patient
page and adding a patient with the duplicate check; browsing templates. New consent and records come next.

## Structure

- `lib/main.dart`: restores the language, the session and the biometric lock before the first frame.
  `lib/app.dart`: `MaterialApp.router` with dl_core's `LockGate`, `IdleSignOut` (web), `OfflineBanner` and `WebFrame`.
- `lib/app_overrides.dart`: what the app plugs into `packages/dl_core`: `CoreConfig(keyPrefix: 'consent',
  appName: 'Dental Consent')` with the core's strings from the app's ARB files (`ConsentCoreStrings`), and
  `appSessionProvider` (`AuthSession`). Device keys are `consent.*`, never DentLegal's.
- `lib/features/auth/`: `HttpAuthRepository` (`POST /auth/login`, `GET /me`, `POST /auth/logout`, mapped like the
  DentLegal app's) and `FakeAuthRepository` (fake data: 551234417 or ahmed@example.com, `Demo-pass-2026`; 551110001 is
  an account not activated yet). Activation and the profile are done in the DentLegal app: an account that hasn't
  finished them gets a message saying so. A 401 anywhere signs out (`apiClientProvider.onUnauthorized`).
- `lib/features/entitlement/`: `GET /dc/entitlement` (`{"data": {"entitled": bool, "reason": string|null}}`) after every
  sign-in; not entitled or a failed check stops at the gate (retry, sign-out). Fake data is always entitled.
- `lib/core/router/app_router.dart`: go_router; `redirectFor` sends signed-out users to sign-in and signed-in ones through
  the check to the gate or home.
- `lib/features/patients/` (`docs/dental-consent-api.md` §4): `HttpPatientRepository` (`/dc/patients/search|match`,
  `POST /dc/patients`, `GET /dc/patients/{id}`; the 409s `patient_duplicate` / `patient_file_no_exists` become
  `PatientConflict`) and `FakePatientRepository` (30 synthetic patients; `1012345678`, `F-20931` and «محمد عبدالله»
  show the three duplicate outcomes). One search field tells a national ID (10 digits, Arabic-Indic accepted), a file
  number and name words apart (`patient_query.dart`). `PatientIdentityForm` takes initial values and «uncertain»
  fields that block submit until touched, for the examination-sheet reading later; in fake data,
  `/home/patients/new?ocr_preview` shows it. Patient screens block screenshots (dl_core `ScreenGuard`).
- `lib/features/library/` (§5, read-only): specialties → procedures → template, plus the general forms. The template
  page shows both languages (side by side from 720 px wide, with a toggle; stacked on phones), renders the body subset
  (`template_body.dart`: paragraphs, `- ` bullets, `**bold**`, `{{tooth}}`/`{{area}}` chips), the version, the
  section type, the LA/radiography condition, the edit policy, and a draft badge, banner and watermark. Fake data: the
  Appendix B catalogue and five templates of clearly marked sample text.
- The `/dc` requests carry no clinic headers themselves; the API client adds `X-Clinic-Id` / `X-Doctor-Id` centrally.
- `lib/features/home/`: the dashboard (new consent, records, patients, templates, settings); new consent and records
  open a «coming soon» page for now. `lib/features/settings/`: language (Arabic/English, kept on the device as `consent.locale`;
  the direction follows it), theme (dl_core, `consent.theme_mode`), biometric lock, sign-out.
- `lib/l10n/app_ar.arb` (template) and `app_en.arb`: every UI string, generated into `AppLocalizations` by
  `flutter pub get` or any build (`l10n.yaml`; the generated Dart files are not committed).
- Riverpod and freezed code generation: the `.g.dart` and `.freezed.dart` files are committed, as in `mobile/`. After
  changing a provider or model: `dart run build_runner build -d && dart format lib test`.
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
