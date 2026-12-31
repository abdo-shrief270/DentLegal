# Dental Consent — consent app

The informed-consent app for dental clinics on the DentLegal platform (plan: [`DENTAL_CONSENT_PLAN.md`](../../docs/plans/DENTAL_CONSENT_PLAN.md)
§9). It uses the same back end, database and user accounts as the DentLegal app in [`apps/mobile/`](../mobile/README.md):
doctors sign in with their DentLegal account. It has its own store listings, bundle IDs and logo. Without
`MOCK_DATA=false` it runs on fake data (synthetic, no network), as the CI web preview does.

**Status: app foundation (plan step C1), patients (C2.1, app side), the examination-sheet reading (C2.4), the
read-only template library, and the new-consent wizard, preview and records (C5.4).** Sign-in with
the DentLegal account, the subscription (entitlement) gate, the app shell and settings; clinics with their members,
grants and branding; patient search, the patient page and adding a patient with the duplicate check; browsing
templates; creating a consent, its bilingual preview and the records list. Customising the text and presenting
to the patient come next.

## Structure

- `lib/main.dart`: restores the language, the session and the biometric lock before the first frame.
  `lib/app.dart`: `MaterialApp.router` with dl_core's `LockGate`, `IdleSignOut` (web), `OfflineBanner` and `WebFrame`.
- `lib/app_overrides.dart`: what the app plugs into `packages/dl_core`: `CoreConfig(keyPrefix: 'consent',
  appName: 'Dental Consent')` with the core's strings from the app's ARB files (`ConsentCoreStrings`), and
  `appSessionProvider` (`AuthSession`). Device keys are `consent.*`, never DentLegal's.
- `lib/features/auth/`: `HttpAuthRepository` (`POST /auth/login`, mapped like the DentLegal app's; session restore
  and sign-out use `GET /dc/me` and `POST /dc/auth/logout`, which take dentist and employee tokens alike) and `FakeAuthRepository` (fake data: 551234417 or ahmed@example.com, `Demo-pass-2026`; 551110001 is
  an account not activated yet). Activation and the profile are done in the DentLegal app: an account that hasn't
  finished them gets a message saying so. A 401 anywhere signs out (`apiClientProvider.onUnauthorized`).
- `lib/features/entitlement/`: `GET /dc/entitlement` (`{"data": {"entitled": bool, "reason": string|null}}`) after every
  sign-in; not entitled or a failed check stops at the gate (retry, sign-out). Fake data is always entitled.
- `lib/core/router/app_router.dart`: go_router; `redirectFor` sends signed-out users to sign-in and signed-in ones through
  the check to the gate or home.
- `lib/features/clinics/`: clinics, members, grants and branding ([`docs/dental-consent-api.md`](../../docs/dental-consent-api.md)
  §1–3). After the entitlement check `GET /dc/me/context` loads; a doctor without a clinic creates the first one
  (pre-filled from the DentLegal profile's facility name), several clinics (or, for an employee, several doctors) open a
  picker. The choice is kept on the device as `consent.clinic_id` / `consent.doctor_id`; the dashboard's switcher
  changes it. Every `/dc/*` call then carries `X-Clinic-Id`, and `X-Doctor-Id` for an employee
  (`ClinicScopeInterceptor`, installed on dl_core's shared client by `dcApiClientProvider`). A clinic where the
  dentist is admin only (no doctors in the context) can be chosen to manage it, marked «management only»; it sends no
  scope headers, since the API only accepts a clinic where the dentist works as owner or doctor. Settings → Clinic opens the
  details, branding (logos, active logo, 12–30 mm height with a live A4 first-page preview), members and grants;
  owners and admins manage, other members see them read-only. dl_core's client has no PATCH, so `DcRequestInterceptor`
  turns a marked POST into PATCH.
- `lib/features/staff/`: employee activation (`POST /dc/staff/activate`, from «لديك رمز دخول من العيادة؟» on sign-in),
  the one-time access-code sheet (copy, share, shown once) and the grants screen (five permissions per employee and
  doctor). Fake data: Dr Ahmed owns one clinic and is a doctor in a second; 551230010 has no clinic yet; 551230077 is an
  employee (same password); 551230088 activates with `RZ7K-4MPQ`.
- `lib/features/patients/` (`docs/dental-consent-api.md` §4, §9.2): `HttpPatientRepository` (`/dc/patients/search|match`,
  `POST /dc/patients`, `GET /dc/patients/{id}`; the 409s `patient_duplicate` / `patient_file_no_exists` become
  `PatientConflict`) and `FakePatientRepository` (30 synthetic patients; `1012345678`, `F-20931` and «محمد عبدالله»
  show the three duplicate outcomes; every patient has a synthetic `05000002xx` mobile, p-002 and p-003 share one). One
  search field tells a mobile (`05…`, `9665…`, `+9665…`, sent as `05XXXXXXXX`), a national ID (10 digits,
  Arabic-Indic accepted), a file number and name words apart (`patient_query.dart`). Mobiles are normalised to
  `+9665XXXXXXXX` (`domain/mobile.dart`), shown as `050 000 0123` while typed and masked (`05•• ••• 4417`) everywhere
  else. File numbers are normalised as the server does (no spaces or
  dashes, upper case), so `F-20931` comes back as `F20931`. A 403 (`clinic_membership_required`, `grant_required`,
  `entitlement_required`) shows a plain message (`core/l10n/access_errors.dart`). `PatientIdentityForm` (CR-1): name, national ID and mobile
  required; «ليس لدى المريض جوال» and an age under 18 bring the «هذا الرقم لولي الأمر» switch (on by default,
  `mobile_owner`); age optional, 0–120, never calculated; «تم التحقق من وثيقة الهوية» (`id_document_checked`); the 422
  field codes shown on their fields. It takes initial values, «uncertain» fields (amber, block submit until touched)
  and «unread» fields (violet; required ones must be typed, optional ones may stay empty); the examination-sheet reading uses it with the duplicate review
  (`widgets/duplicate_review.dart`). Patient screens block screenshots (dl_core `ScreenGuard`).
- `lib/features/ocr/` (§7, plan §7): the examination sheet. **Entry point: `captureIdentity(context)`**
  (`presentation/ocr_flow_page.dart`) → `IdentityResult {patientId, ocrJobId, identitySource: ocr|manual, idDocumentChecked}` or null if
  closed; `manual: true` opens the manual form directly. Steps on one screen: camera or gallery (`image_picker`,
  Android/iOS) or the file chooser (`file_picker`, web and desktop) → crop with corner handles and quarter turns (our
  own `SheetCropEditor`, no package: same Dart on every platform, nothing native outside the screen guard) and
  «تحسين» (greyscale + contrast) → upload (`POST /dc/ocr/jobs`) and a GET every second for at most 60 s → review: the
  image with the five source boxes (§9.3: name, national ID, mobile, age, file number) (normalised, `domain/box_geometry.dart`; tap a box to zoom onto it) beside (≥ 720
  px) or above the pre-filled form, an uncertain read (amber, touch before continuing) told apart from a field not read
  (violet: name, ID and mobile typed, age and file number may stay empty) → the patients duplicate
  check and create/link → `POST /dc/ocr/jobs/{id}/confirm` with `corrected_fields`. «Enter manually instead» is on
  every step. The image work (`domain/image_prep.dart`, the `image` package) runs in `compute`: orientation applied,
  EXIF dropped, long edge ≤ 2,400 px, JPEG 85 (stepping down if over 10 MB). Images stay in memory; the picker's
  temporary file is deleted at once. Fake data (`FakeOcrRepository`) reads every sheet as a synthetic patient after
  2.5 s (name, mobile and age certain, national ID uncertain, file number unread); `tool/gen_exam_sheet.py` draws a matching demo
  sheet. The patients screen's «قراءة ورقة الفحص» runs the flow and opens the patient.
- `lib/features/library/` (§5, read-only): specialties → procedures → template, plus the general forms. The template
  page shows both languages (side by side from 720 px wide, with a toggle; stacked on phones), renders the body subset
  (`template_body.dart`: paragraphs, `- ` bullets, `**bold**`, `{{tooth}}`/`{{area}}` chips), the version, the
  section type, the LA/radiography/minor condition, the edit policy, the layout (`side_by_side` or `sequential`), and a
  draft badge, banner and watermark; a 409 `template_not_published` says the template is not approved yet. Fake data
  (`data/fake_library_data.dart`) is generated by `tool/gen_fake_library.py` from the back end's
  `ConsentLibrarySeeder` catalogue and the demo templates in `apps/api/database/seeders/consent-templates/`; all are
  drafts, as on a demo clinic. Re-run the script when those change.
- `lib/features/wizard/` (§8): «إقرار جديد», from the home card or a patient's page. Steps: patient (search, add,
  or «قراءة ورقة الفحص» through the `IdentityCapture` interface, `domain/identity_capture.dart`, whose default is the
  OCR flow's `captureIdentity`) → type (treatment, or a general template) → specialty and procedures (up to 10,
  reorderable, FDI tooth and area per procedure) → questions (LA and radiography pre-ticked from the procedures; GA
  planned creates the linked GA consent; minor adds the guardian) → language layout (side by side on tablets, sequential
  on phones by default) → review → `POST /dc/consents` (one `Idempotency-Key` per unchanged request) → the preview.
  State in the `NewConsentWizard` notifier (survives going back; validated per step; tablet layout from 720 px).
- `lib/features/consents/` (§8): `HttpConsentRepository` (`/dc/consents` create, list with cursor, get, preview) and
  `FakeConsentRepository` with `FakeComposer`, which follows the contract's composition rules (block keys `p<n>.s<ord>`,
  `m.la.s<n>`, `m.rad.s<n>`, `g.s<n>`; order body → modules → general → closing; the GA record) on the fake library.
  The preview page: header with the logo at its mm height, blocks grouped by procedure, modules, general and closing,
  both languages, policy/mandatory/condition badges, the draft watermark and banner, the linked GA card. Records:
  status chips, search by patient name, paging, empty/error/offline states, the record page; the patient page lists
  that patient's consents.
- `lib/features/customize/` (§10): «تخصيص النص» from a draft's preview. The editor shows every block with its
  policy badges and explains locked ones; mode A adds additions blocks (`x<n>`) or appends to blocks that accept it,
  mode B replaces editable text and removes non-mandatory blocks (a reason where deletion is restricted). Changes
  collect locally and «حفظ النسخة المخصصة لهذا المريض» posts them with `base_revision_no`; a `revision_conflict`
  offers to reload, per-change errors show on their block. Also the server diff (per language) and change log,
  reset, submit for review, the revisions list, a markup toolbar (`- ` bullets, `**bold**`, 4,000 characters), and
  on tablets (900 px) a live preview beside the editor. `HttpCustomizationRepository`; offline, `FakeConsentRepository`
  applies the same rules (`domain/change_rules.dart`) and word diff (`domain/word_diff.dart`).
- The `/dc` requests carry no clinic headers themselves; the API client adds `X-Clinic-Id` / `X-Doctor-Id` centrally.
- `lib/features/home/`: the dashboard (new consent, records, patients, templates, settings). `lib/features/settings/`: language (Arabic/English, kept on the device as `consent.locale`;
  the direction follows it), theme (dl_core, `consent.theme_mode`), biometric lock, sign-out.
- `lib/l10n/app_ar.arb` (template) and `app_en.arb`: every UI string, generated into `AppLocalizations` by
  `flutter pub get` or any build (`l10n.yaml`; the generated Dart files are not committed).
- Riverpod and freezed code generation: the `.g.dart` and `.freezed.dart` files are committed, as in `apps/mobile/`. After
  changing a provider or model: `dart run build_runner build -d && dart format lib test`.
- `assets/branding/`: logo sources and exports ([README](assets/branding/README.md)). `assets/fonts/`: Tajawal (OFL).
- `store/`: App Store and Google Play listing text.

## Release builds

The build setup mirrors `apps/mobile/` so the same GitHub Actions pipeline can be copied for it.

Two flavours (Android; `flutter run` without `--flavor` uses `staging`): `staging` (`sa.dentlegal.consent.staging`,
«Dental Consent تجريبي», installs next to production) and `prod` (`sa.dentlegal.consent`, «Dental Consent»). iOS has
no flavours, like `apps/mobile/`: one app, `sa.dentlegal.consent`, its API chosen by `API_BASE_URL`. Always build releases
with the script; it turns fake data off and sets the API host, the `X-App-Version` from `pubspec.yaml` and the environment:

```bash
API_BASE_URL=https://api.<domain> tool/build_release.sh prod appbundle
API_BASE_URL=https://api-staging.<domain> tool/build_release.sh staging apk
API_BASE_URL=https://api.<domain> tool/build_release.sh prod web
```

`ERROR_TRACKING_DSN=…` adds crash reporting. Debug symbols go to `build/symbols/<flavor>`.

**Android upload key:** a separate key from DentLegal's (its own Play app), never in git. `android/key.properties`
(ignored by git) or, in CI, `ANDROID_KEYSTORE_PATH`, `ANDROID_KEYSTORE_PASSWORD`, `ANDROID_KEY_ALIAS` and
`ANDROID_KEY_PASSWORD`, exactly as in `apps/mobile/README.md`. Without a key, release builds are signed with the debug key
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
