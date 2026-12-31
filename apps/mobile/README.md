# DentLegal — dentist app

Flutter app for dentists (Android and iOS), Project 1. See `PROJECT1_PLAN.md` §6. Arabic only, right-to-left, using the UI from the approved prototype (`docs/prototype/prototype/`, screens `m*`).

## Stack

| Concern | Choice |
|---|---|
| Flutter / Dart | 3.50 / 3.14 (Material from `package:material_ui`) |
| State | Riverpod 3 with code generation (`@riverpod`) |
| Models | freezed 4 |
| Navigation | go_router (`StatefulShellRoute` for the four tabs) |
| Dates | Hijri (Umm al-Qura) and Gregorian, Western digits (`packages/dl_core/lib/utils/dates.dart`) |
| Font / icons | Tajawal (OFL, bundled in `assets/fonts/`), Lucide |
| Theme | Light, dark or follow the phone (Account → «المظهر»), kept on the device (`shared_preferences`) |
| PDF | `pdf` + `printing`: the approved reply with the lawyer's stamp, built on the phone and shared from the share sheet |
| Network | `connectivity_plus`: a notice over every screen while offline |

## Structure

```
lib/
  app_overrides.dart  what DentLegal plugs into dl_core (its auth session, device key prefix and name)
  core/          router, bottom bar, DentLegal-only widgets (logo, citation chip, rating row, strength gauge)
  features/
    auth/        onboarding, sign-in (phone or email + password), activation code, profile completion
    cases/       home, cases list, case details, processing, analysis, draft, approved reply and its PDF
    case_wizard/ four-step new-case wizard and document picker
    consult/     AI legal assistant chat, and «اسأل عن قضيتك» (follow-up questions about one case)
    account/     account, feedback
```

The app-agnostic core (API client, token store, biometric lock, idle sign-out, screenshot guard, theme and palette,
connectivity, error tracking, dates, shared widgets) lives in [`../packages/dl_core`](../../packages/dl_core/README.md),
shared with the Dental Consent app.

Notes on behaviour that is easy to miss:

- **Answers as they are written.** A pending answer is polled every second; the text written so far (`partial_text`)
  shows in the chat until the full answer arrives with its sources.
- **Weak network in the wizard.** The case is created once, then each file is uploaded on its own (three tries on a
  dropped connection). If one still fails, «إعادة المحاولة» sends only the files left, to the same case.
- **Colours.** `AppColors` follows the active brightness; the app root sets it and rebuilds every screen when it
  changes, so use `AppColors.*` (not fixed `Color(...)` values) for anything that must work in both themes.

Every feature is split into `domain/` (models, repository interfaces), `data/` (fake and HTTP repositories) and `presentation/` (pages, widgets, providers). Screens depend only on the repository interfaces; the providers pick the fake or the HTTP implementation.

## Real API mode

```bash
flutter run --dart-define=MOCK_DATA=false --dart-define=API_BASE_URL=http://10.0.2.2:8000
```

`API_BASE_URL` is the Laravel host without `/api/v1` (`10.0.2.2` is the Android emulator's alias for the dev machine; on a phone use the machine's LAN address, or the staging HTTPS host). `APP_VERSION` defaults to `1.0.0 (1)` and must stay equal to `version` in `pubspec.yaml`: the API refuses builds below `DENTLEGAL_MIN_APP_VERSION` with 426.

| Piece | Where |
|---|---|
| HTTP client: JSON, `X-App-Version`, bearer token, error envelope → `ApiError` (Arabic message), 401 → back to sign-in | `packages/dl_core/lib/api/api_client.dart` |
| Token: Keychain / Keystore via `flutter_secure_storage`; restored before the first frame | `packages/dl_core/lib/api/token_store.dart`, `lib/main.dart` |
| Auth: sign-in with phone or email + password, activation code (first sign-in and forgotten password), device registration, profile, versioned consents, logout, account deletion | `features/auth/data/http_auth_repository.dart` |
| Cases: list, detail, create + encrypted uploads, analysis start (idempotency key), status polling every 3 s, analysis, draft, send for review (records the lawyer-access consent), ratings, «نص المادة» | `features/cases/data/http_cases_repository.dart`, `api_mappers.dart` |
| Consultant: suggested questions, threads, polling the answer every 2 s | `features/consult/data/http_consult_repository.dart` |
| Feedback | `features/account/data/http_feedback_repository.dart` |
| Documents: PDF from Files (`file_picker`), photo from the camera (`image_picker`); ≤ 20 MB | `features/case_wizard/data/device_document_picker.dart` |
| Dictation («الإملاء الصوتي», Arabic or English): the mic beside the complaint facts, the new stage's notes and the consultant's question. The OS recogniser through `speech_to_text` (iOS Speech, Android SpeechRecognizer), on-device when the device has the language's model: Android prefers its offline recogniser; iOS requires on-device recognition and, when the language has no on-device model, retries with Apple's default recogniser, which may process the audio on Apple's servers. The app never uploads or keeps audio; only the words come back, into the field, editable before sending. Hidden on the web and desktop (browser speech APIs may send audio to a server). Permissions: iOS `NSMicrophoneUsageDescription` + `NSSpeechRecognitionUsageDescription`, Android `RECORD_AUDIO` + the `android.speech.RecognitionService` query | `core/dictation/`, `core/widgets/dictation_button.dart` |

Tests: `test/api/` runs the HTTP layer against recorded API shapes with a fake Dio adapter (no network). `test_live/` is a smoke test against a running Laravel with the demo seeder (sign in with the demo dentist's password, profile, create a case with a PDF, list, logout); see the command at the top of the file. It passed against the current backend.

Protections (real API mode on a device):

| | |
|---|---|
| Biometric lock (S5.4) | `local_auth`: locked on a signed-in cold start and after 5 minutes in the background; the switch in «حسابي» (on by default, turning it on asks for the biometric); «تسجيل الدخول بكلمة المرور» signs out to the password sign-in. `packages/dl_core/lib/security/` |
| Document viewer (S3.12) | Tap a document on the case screen: the original comes through the 5-minute signed link into memory (PDF with `pdfrx`, images with zoom), never to disk, with screenshots blocked |
| Screenshot protection (S9.1) | `screen_protector` on the document viewer, analysis, draft and approved screens (Android FLAG_SECURE, iOS screenshot protection); iOS app-switcher snapshot blurred |

Still to add: push (`firebase_messaging`, once the Firebase project exists) and the native document scanner. Not yet run on a physical device: camera, file picker, secure storage, biometrics, screenshot blocking and dictation are checked by the analyzer and unit tests only.

## Fake data mode

All data is synthetic and lives in memory (`features/*/data/fake_*.dart`). Every tab shows a «بيانات تجريبية» badge while `MOCK_DATA` is on (the default, used by the web preview). No real patient data is used anywhere.

Demo sign-in:

| Phone | Result |
|---|---|
| `551234417` | Dr Ahmed, profile complete, three sample cases |
| any other number starting with 5 | new account → profile completion |
| `500000000` | "not invited" error |

Sign in as `551234417` (or `ahmed@example.com`) with `Demo-pass-2026`; «لديّ رمز تفعيل» with any number starting with 5 and the code `DEMO-2026` creates a new account. The analysis pipeline runs in about seven seconds.


## Integration test

`test/flows/consult_flow.dart` is the critical path from §6.8: sign in with phone and password, open the consultant, ask, then
open a cited source's text. It runs twice:

- in CI, as a widget test on the fake data (`test/consult_flow_test.dart`);
- on an emulator or phone against staging, with the real API and plugins:

```bash
flutter test integration_test --flavor prod --dart-define=MOCK_DATA=false --dart-define=API_BASE_URL=https://api.dent-legal.com --dart-define=E2E_LOGIN=05XXXXXXXX --dart-define=E2E_PASSWORD=…
```

`E2E_LOGIN` / `E2E_PASSWORD` are a test dentist account (phone or email) whose profile is complete, activated once
with a code from the admin portal. Before launch only: synthetic data on the production server.

## Release builds

Two flavors (Android; `flutter run` without `--flavor` uses `staging`): `staging` (`sa.dentlegal.dentlegal.staging`, «DentLegal تجريبي», installs next to production)
and `prod` (`sa.dentlegal.dentlegal`). Always build releases with the script; it turns fake data off and sets the API
host, the `X-App-Version` from `pubspec.yaml` and the environment:

```bash
API_BASE_URL=https://api.<domain> tool/build_release.sh prod appbundle
```

```bash
API_BASE_URL=https://api-staging.<domain> tool/build_release.sh staging apk
```

`ERROR_TRACKING_DSN=…` adds crash reporting (§8.6). Debug symbols go to `build/symbols/<flavor>`; keep them with each
release to read obfuscated stack traces.

**Android upload key** (once, kept by the client and Abdelrahman in the password manager, never in git):

```bash
keytool -genkey -v -keystore dentlegal-upload.jks -keyalg RSA -keysize 2048 -validity 10000 -alias upload
```

Then `android/key.properties` (ignored by git):

```properties
storeFile=/path/to/dentlegal-upload.jks
storePassword=…
keyAlias=upload
keyPassword=…
```

In CI the same values come from `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and
`ANDROID_KEY_PASSWORD`. Without a key, release builds are signed with the debug key so they run locally; Google Play
rejects those, so an unsigned store build can't go out by mistake. Enrol in Play App Signing when creating the app.

**Build on GitHub instead of a laptop:** Actions → **Mobile release** → Run workflow (environment `production` or
`staging`, `appbundle` or `apk`). It needs the variable `API_HOST` and the secrets `ANDROID_KEYSTORE_BASE64`
(`base64 -w0 dentlegal-upload.jks`), `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and `ANDROID_KEY_PASSWORD`, and stops
if the keystore is missing. The signed `.aab` and its debug symbols are attached to the run as one artifact. The version code is the
run number + 2, so every upload is higher than the last (Play rejects a reused one). The Play listing, Data safety
answers and store images: [`store/google-play`](store/google-play/README.md). With `play_track` set (and the secret
`PLAY_SERVICE_ACCOUNT_JSON`), the run uploads the bundle to that Play track itself.

**Web (app.<domain>):** the same app for the browser, so dentists can use it before the store apps are approved.
`tool/build_release.sh prod web` builds it; the deploy workflow does that on every production deploy and Caddy serves
it with a strict CSP. On a wide screen it stays a phone-width column (`WebFrame`); biometrics and screen protection are
skipped on web. It signs in with a bearer token (device platform `web`); the API allows its origin without credentials.

**iOS (TestFlight):** Actions → **Mobile iOS release** → Run workflow, from a `v*` tag for production (the
production environment only accepts tags). It builds on a GitHub macOS runner (free for this
public repository), signs with the App Store Connect API key and uploads to App Store Connect; the build shows under
TestFlight after Apple's processing. Signing files are made through the API (codemagic-cli-tools): the first run creates
the Apple Distribution certificate and the App Store profile for `sa.dentlegal.dentlegal`, later runs reuse them. Secrets:
`APP_STORE_CONNECT_KEY_ID`, `APP_STORE_CONNECT_ISSUER_ID`, `APP_STORE_CONNECT_KEY_P8` (the .p8 text) and
`IOS_CERTIFICATE_PRIVATE_KEY` (made once: `ssh-keygen -t rsa -b 2048 -m PEM -f ios_cert_key -q -N ""`, paste
`ios_cert_key`; keep it, it is the certificate's private key). The build number is the run number + 2, so every upload
is higher than the last. iOS has no flavors: the environment input picks the API. `submit: app_store_review` also
submits the version for App Store review with the text in [`store/app-store`](store/app-store/README.md).

## Commands

```bash
flutter pub get
dart run build_runner build   # after changing @riverpod or @freezed code
flutter analyze               # must report no issues
flutter test
flutter run                   # device or emulator
flutter build web --no-web-resources-cdn   # browser preview used for screenshots
```

Formatting uses a 160-character line (`analysis_options.yaml`): `dart format lib test`.
