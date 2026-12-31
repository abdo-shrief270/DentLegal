import 'package:flutter/foundation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import 'device_dictation_engine.dart';

part 'dictation_engine.g.dart';

/// The language the dentist dictates in. Arabic first: ar-SA when the device has it, any Arabic otherwise.
enum DictationLanguage {
  arabic(preferred: ['ar-SA'], prefix: 'ar', short: 'ع', name: 'العربية'),
  english(preferred: ['en-US', 'en-GB'], prefix: 'en', short: 'EN', name: 'الإنجليزية');

  const DictationLanguage({required this.preferred, required this.prefix, required this.short, required this.name});

  /// Locale ids tried in order before any other locale of the language.
  final List<String> preferred;
  final String prefix;

  /// The label on the toggle.
  final String short;

  /// The language's Arabic name, for messages and semantics.
  final String name;

  DictationLanguage get other => this == arabic ? english : arabic;

  /// The device locale id to listen in: the first [preferred] one the recogniser offers, then any of the language, then
  /// the first preferred id as is (some Android recognisers list no locales and still accept the id).
  String pickLocale(Iterable<String> available) {
    String norm(String id) => id.replaceAll('_', '-').toLowerCase();
    final ids = available.toList();
    for (final want in preferred) {
      for (final id in ids) {
        if (norm(id) == want.toLowerCase()) return id;
      }
    }
    for (final id in ids) {
      final n = norm(id);
      if (n == prefix || n.startsWith('$prefix-')) return id;
    }
    return preferred.first;
  }
}

enum DictationFailure {
  /// The microphone or speech recognition permission was refused.
  permissionDenied,

  /// The device has no speech recogniser, or it is turned off.
  recognizerUnavailable,

  /// The recogniser has no model for the chosen language.
  languageUnavailable,

  /// Nothing was heard.
  noSpeech,
  other,
}

class DictationException implements Exception {
  const DictationException(this.failure);
  final DictationFailure failure;

  @override
  String toString() => 'DictationException(${failure.name})';
}

/// Dictation into a text field with the operating system's own recogniser (iOS Speech, Android SpeechRecognizer).
/// The audio is not uploaded by the app nor stored; only the recognised words come back, as editable text.
abstract interface class DictationEngine {
  /// Whether this platform offers dictation at all; the mic button is hidden otherwise.
  bool get isSupported;

  /// Prepares the recogniser, asking for the microphone and speech permissions the first time.
  /// Throws [DictationException] when dictation cannot start.
  Future<void> prepare();

  /// Starts listening. [onWords] gets the session's whole transcript so far each time it changes, `isFinal` on the last
  /// one; [onDone] when listening ended (a tap, silence, or the time limit); [onError] when it failed.
  /// Throws [DictationException] when it cannot start.
  Future<void> listen({
    required DictationLanguage language,
    required void Function(String words, bool isFinal) onWords,
    required VoidCallback onDone,
    required void Function(DictationFailure failure) onError,
  });

  /// Stops listening; the final words still arrive.
  Future<void> stop();

  /// Stops listening and drops what was not delivered yet.
  Future<void> cancel();
}

/// The web and desktop: hidden. Browser speech APIs may send the audio to a server, which dictation here must not do.
class UnsupportedDictationEngine implements DictationEngine {
  const UnsupportedDictationEngine();

  @override
  bool get isSupported => false;

  @override
  Future<void> prepare() async => throw const DictationException(DictationFailure.recognizerUnavailable);

  @override
  Future<void> listen({
    required DictationLanguage language,
    required void Function(String words, bool isFinal) onWords,
    required VoidCallback onDone,
    required void Function(DictationFailure failure) onError,
  }) async => throw const DictationException(DictationFailure.recognizerUnavailable);

  @override
  Future<void> stop() async {}

  @override
  Future<void> cancel() async {}
}

@Riverpod(keepAlive: true)
DictationEngine dictationEngine(Ref ref) {
  final mobile = !kIsWeb && (defaultTargetPlatform == TargetPlatform.iOS || defaultTargetPlatform == TargetPlatform.android);
  return mobile ? DeviceDictationEngine() : const UnsupportedDictationEngine();
}

/// The language picked on the mic's toggle, shared by every field for the session. Arabic by default.
@Riverpod(keepAlive: true)
class DictationLanguageSetting extends _$DictationLanguageSetting {
  @override
  DictationLanguage build() => DictationLanguage.arabic;

  void toggle() => state = state.other;
}
