import 'dart:ui' show Locale;

import 'package:dl_core/config/core_config.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';
import 'package:shared_preferences/shared_preferences.dart';

part 'locale_setting.g.dart';

/// Arabic (the default, right to left) or English (left to right). Kept on the device like dl_core's theme setting,
/// under `<keyPrefix>.locale` (`consent.locale`).
@Riverpod(keepAlive: true)
class LocaleSetting extends _$LocaleSetting {
  static const supported = [Locale('ar'), Locale('en')];
  static const fallback = Locale('ar');

  String get _key => ref.read(coreConfigProvider).key('locale');

  /// Completes once the saved choice is read; `main` awaits it so the first frame is in the right language.
  Future<void> loaded = Future.value();

  bool _changed = false;

  @override
  Locale build() {
    loaded = _load();
    return fallback;
  }

  Future<void> _load() async {
    try {
      final saved = (await SharedPreferences.getInstance()).getString(_key);
      final locale = supported.where((l) => l.languageCode == saved).firstOrNull;
      // A choice made while loading wins over the saved one.
      if (locale != null && !_changed) state = locale;
    } on Object {
      // No preferences (a blocked web storage): stay in Arabic.
    }
  }

  Future<void> set(Locale locale) async {
    _changed = true;
    state = locale;
    try {
      await (await SharedPreferences.getInstance()).setString(_key, locale.languageCode);
    } on Object {
      // The choice still applies until the app is closed.
    }
  }
}
