import 'package:dl_core/config/core_config.dart';
import 'package:dl_core/session/app_session.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'core/l10n/consent_core_strings.dart';
import 'features/auth/presentation/auth_session.dart';

/// Device keys are `consent.*`, so the app never reads or clears DentLegal's token on a device that has both.
const consentKeyPrefix = 'consent';
const consentAppName = 'Dental Consent';

/// What Dental Consent plugs into dl_core: its device keys and name, its localised core strings, and its auth
/// controller as the session. Every root container of the app (main and the widget tests) starts with these.
final consentOverrides = <Override>[
  coreConfigProvider.overrideWith((ref) => CoreConfig(keyPrefix: consentKeyPrefix, appName: consentAppName, strings: ConsentCoreStrings(ref))),
  appSessionProvider.overrideWith(AuthSession.new),
];
