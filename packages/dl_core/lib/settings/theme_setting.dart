import 'package:material_ui/material_ui.dart' show ThemeMode;
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../config/core_config.dart';

part 'theme_setting.g.dart';

/// Light, dark or follow the phone. Kept on the device only (not a secret, not synced to the account).
@Riverpod(keepAlive: true)
class ThemeSetting extends _$ThemeSetting {
  /// `<keyPrefix>.theme_mode`.
  String get _key => ref.read(coreConfigProvider).key('theme_mode');

  @override
  ThemeMode build() {
    _load();
    return ThemeMode.system;
  }

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      final mode = ThemeMode.values.where((m) => m.name == saved).firstOrNull;
      if (mode != null) state = mode;
    } on Object {
      // No preferences (tests, a blocked web storage): keep following the phone.
    }
  }

  Future<void> set(ThemeMode mode) async {
    state = mode;
    try {
      await (await SharedPreferences.getInstance()).setString(_key, mode.name);
    } on Object {
      // The choice still applies until the app is closed.
    }
  }
}
