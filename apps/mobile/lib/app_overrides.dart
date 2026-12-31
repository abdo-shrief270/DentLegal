import 'package:dl_core/config/core_config.dart';
import 'package:dl_core/session/app_session.dart';
import 'package:flutter_riverpod/misc.dart' show Override;

import 'features/auth/presentation/auth_session.dart';

/// What DentLegal plugs into dl_core: its device keys and name, and its auth controller as the session. Every root
/// container of the app (main, widget and integration tests) starts with these.
final dentLegalOverrides = <Override>[
  coreConfigProvider.overrideWithValue(const CoreConfig(keyPrefix: 'dentlegal', appName: 'DentLegal')),
  appSessionProvider.overrideWith(AuthSession.new),
];
