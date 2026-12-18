import 'package:dl_core/config/core_config.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../l10n/app_localizations.dart';
import '../settings/locale_setting.dart';

/// dl_core's strings (lock screen, biometric prompts, offline banner, idle sign-out) from the app's ARB files, in the
/// language chosen now. Each read looks the language up, so the [CoreConfig] holding this never has to be rebuilt (the
/// token store and the API client depend on it).
class ConsentCoreStrings implements CoreStrings {
  ConsentCoreStrings(this._ref);

  final Ref _ref;

  AppLocalizations get _l10n => lookupAppLocalizations(_ref.read(localeSettingProvider));

  @override
  String Function(String appName) get lockTitle => _l10n.coreLockTitle;

  @override
  String Function(String appName) get unlockReason => _l10n.coreUnlockReason;

  @override
  String get lockBody => _l10n.coreLockBody;

  @override
  String get unlockButton => _l10n.coreUnlockButton;

  @override
  String get signInInstead => _l10n.coreSignInInstead;

  @override
  String get enableLockReason => _l10n.coreEnableLockReason;

  @override
  String get offline => _l10n.coreOffline;

  @override
  String get idleSignedOut => _l10n.coreIdleSignedOut;
}
