import 'package:flutter/foundation.dart';
import 'package:speech_to_text/speech_recognition_error.dart';
import 'package:speech_to_text/speech_recognition_result.dart';
import 'package:speech_to_text/speech_to_text.dart';

import 'dictation_engine.dart';

/// [DictationEngine] on the OS recogniser through `speech_to_text`.
///
/// It asks for on-device recognition. Android prefers the offline recogniser (Android 12+ when the device has one) and
/// otherwise uses the device's default recogniser service. iOS requires on-device recognition when the language's
/// model is on the device; when it is not, the listen is retried with Apple's default recogniser, which may process
/// the audio on Apple's servers (mobile/README.md, Dictation). The app itself never uploads or keeps audio.
class DeviceDictationEngine implements DictationEngine {
  DeviceDictationEngine([SpeechToText? speech]) : _speech = speech ?? SpeechToText();

  final SpeechToText _speech;
  bool _ready = false;
  List<String>? _localeIds;

  void Function(String words, bool isFinal)? _onWords;
  VoidCallback? _onDone;
  void Function(DictationFailure failure)? _onError;

  @override
  bool get isSupported => true;

  @override
  Future<void> prepare() async {
    if (_ready) return;
    // The plugin keeps the first listeners it is given, so they route to the current session's callbacks.
    final ok = await _speech.initialize(onError: _handleError, onStatus: _handleStatus);
    if (!ok) {
      final permitted = await _speech.hasPermission;
      throw DictationException(permitted ? DictationFailure.recognizerUnavailable : DictationFailure.permissionDenied);
    }
    _ready = true;
  }

  @override
  Future<void> listen({
    required DictationLanguage language,
    required void Function(String words, bool isFinal) onWords,
    required VoidCallback onDone,
    required void Function(DictationFailure failure) onError,
  }) async {
    await prepare();
    _localeIds ??= (await _speech.locales()).map((l) => l.localeId).toList();
    final localeId = language.pickLocale(_localeIds!);
    _onWords = onWords;
    _onDone = onDone;
    _onError = onError;
    try {
      await _start(localeId, onDevice: true);
    } on ListenFailedException {
      // iOS refuses on-device recognition when the language has no on-device model: retry with the default recogniser.
      await _speech.cancel();
      // Let the refused session wind down on the native side before the new one starts.
      await Future<void>.delayed(const Duration(milliseconds: 300));
      _onWords = onWords;
      _onDone = onDone;
      _onError = onError;
      try {
        await _start(localeId, onDevice: false);
      } on ListenFailedException {
        throw const DictationException(DictationFailure.languageUnavailable);
      }
    }
  }

  Future<void> _start(String localeId, {required bool onDevice}) => _speech.listen(
    onResult: _handleResult,
    listenOptions: SpeechListenOptions(
      localeId: localeId,
      onDevice: onDevice,
      partialResults: true,
      listenMode: ListenMode.dictation,
      autoPunctuation: true,
      cancelOnError: true,
      pauseFor: const Duration(seconds: 4),
      listenFor: const Duration(minutes: 2),
    ),
  );

  void _handleResult(SpeechRecognitionResult r) => _onWords?.call(r.recognizedWords, r.finalResult);

  void _handleStatus(String status) {
    if (status == SpeechToText.doneStatus) _finish()?.call();
  }

  void _handleError(SpeechRecognitionError e) {
    final onError = _onError;
    _finish();
    onError?.call(failureFor(e.errorMsg));
  }

  VoidCallback? _finish() {
    final done = _onDone;
    _onWords = null;
    _onDone = null;
    _onError = null;
    return done;
  }

  @override
  Future<void> stop() => _speech.stop();

  @override
  Future<void> cancel() async {
    final done = _finish();
    await _speech.cancel();
    done?.call();
  }

  /// The plugin's error codes (its README lists them per platform).
  @visibleForTesting
  static DictationFailure failureFor(String code) => switch (code) {
    'error_permission' || 'error_speech_recognizer_request_not_authorized' => DictationFailure.permissionDenied,
    'error_language_not_supported' || 'error_language_unavailable' || 'error_assets_not_installed' => DictationFailure.languageUnavailable,
    'error_no_match' || 'error_speech_timeout' => DictationFailure.noSpeech,
    'error_speech_recognizer_disabled' || 'error_client' || 'error_busy' || 'error_audio_error' => DictationFailure.recognizerUnavailable,
    _ => DictationFailure.other,
  };
}
