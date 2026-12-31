# dl_core

The app-agnostic core shared by the DentLegal app (`apps/mobile/`) and the Dental Consent app (`apps/consent/`). Both talk to the
same Laravel API (`/api/v1`) with the same user accounts.

Add it with a path dependency:

```yaml
dependencies:
  dl_core:
    path: ../packages/dl_core
```

## What is in it

| Library | What |
| --- | --- |
| `api/` | `ApiClient` (Dio, `X-App-Version`, bearer token, `ApiError` envelope), `ApiConfig` (`API_BASE_URL`, `APP_VERSION`, `MOCK_DATA` dart-defines), `TokenStore`, `apiClientProvider`, `tokenStoreProvider` |
| `config/` | `CoreConfig` (device key prefix, app name, `CoreStrings`) and `coreConfigProvider` |
| `session/` | `AppSession` and `appSessionProvider`, which each app must override |
| `security/` | biometric `AppLock` + `LockGate`, `IdleSignOut` (web), `ScreenGuard`, `Biometrics`, `LockSettings` |
| `connectivity/` | `onlineProvider`, `OfflineBanner` |
| `monitoring/` | `runWithErrorTracking` (Sentry, scrubbed; `ERROR_TRACKING_DSN`) |
| `settings/` | `ThemeSetting` (light / dark / system, kept on the device) |
| `theme/` | `AppColors`, `buildAppTheme` |
| `utils/` | `ltr()` (bidi isolate), `AppDates` (Gregorian + Hijri) |
| `widgets/` | `WebFrame`, `AsyncView`, `AppCard`, `SectionTitle`, `ToneBadge`, `MockBadge` |
| `fake/` | `fakeLatency` for fake repositories |

Import the barrel `package:dl_core/dl_core.dart` or single libraries such as `package:dl_core/api/api_client.dart`.
UI code imports `package:material_ui/material_ui.dart`, not `package:flutter/material.dart`.

## What an app must provide

dl_core knows no app feature. The app's root `ProviderContainer`/`ProviderScope` (in `main` and in every test that
builds the whole app) overrides:

```dart
ProviderContainer(overrides: [
  // Required: the sign-in state, read by the biometric lock and the idle sign-out.
  appSessionProvider.overrideWith(MyAuthSession.new), // implements AppSession { isSignedIn; signOut() }
  // Optional: defaults are DentLegal's (keyPrefix 'dentlegal', appName 'DentLegal', Arabic strings).
  coreConfigProvider.overrideWithValue(const CoreConfig(keyPrefix: 'consent', appName: 'Dental Consent')),
]);
```

The app also sets `ref.read(apiClientProvider).onUnauthorized` (a 401 returns it to sign-in) and calls
`appLockProvider.notifier.init()` after restoring the session. See `apps/mobile/lib/app_overrides.dart` and
`apps/mobile/lib/main.dart`.

The key prefix decides the device keys: `<prefix>.api_token`, `<prefix>.biometric_lock` (secure storage) and
`<prefix>.theme_mode` (preferences). Keep DentLegal on `dentlegal`, or signed-in users lose their session on update.

## Development

```sh
flutter pub get
dart run build_runner build   # after changing a @riverpod provider
flutter analyze && dart format --set-exit-if-changed lib test && flutter test
```
