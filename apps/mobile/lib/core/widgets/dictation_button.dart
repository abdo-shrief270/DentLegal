import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../dictation/dictation_engine.dart';

/// The mic beside a free-text field: dictate instead of typing, in Arabic or English (the «ع / EN» toggle).
///
/// The words appear in the field as they are recognised, at the cursor (the end when the field was not focused),
/// separated by a space, and stay editable: nothing is sent until the dentist sends the form. A second tap or a
/// pause stops listening. Hidden where the platform has no on-device recogniser (the web, desktop).
class DictationButton extends ConsumerStatefulWidget {
  const DictationButton({required this.controller, this.onChanged, super.key});

  final TextEditingController controller;

  /// Called with the field's new text after each insertion (a controller change does not call the field's onChanged).
  final ValueChanged<String>? onChanged;

  @override
  ConsumerState<DictationButton> createState() => _DictationButtonState();
}

class _DictationButtonState extends ConsumerState<DictationButton> with SingleTickerProviderStateMixin {
  late final _pulse = AnimationController(vsync: this, duration: const Duration(milliseconds: 900));
  late final DictationEngine _engine = ref.read(dictationEngineProvider);
  bool _starting = false;
  bool _listening = false;
  bool _heardWords = false;

  /// The field's text around the insertion point when listening started, and what dictation last wrote.
  String _before = '';
  String _after = '';
  String? _written;

  /// Set first in [dispose]: the engine may call back while the element is being torn down.
  bool _disposed = false;

  bool get _alive => mounted && !_disposed;

  @override
  void dispose() {
    _disposed = true;
    if (_listening || _starting) _engine.cancel();
    _pulse.dispose();
    super.dispose();
  }

  Future<void> _toggle() async {
    if (_starting) return;
    if (_listening) {
      HapticFeedback.selectionClick();
      await _engine.stop();
      return;
    }
    final value = widget.controller.value;
    final at = value.selection.isValid ? value.selection.end.clamp(0, value.text.length) : value.text.length;
    _before = value.text.substring(0, at);
    _after = value.text.substring(at);
    _written = null;
    _heardWords = false;
    final language = ref.read(dictationLanguageSettingProvider);
    setState(() => _starting = true);
    try {
      await _engine.listen(language: language, onWords: _onWords, onDone: _onDone, onError: _onError);
      if (!_alive) {
        // The field went away while the recogniser was starting.
        await _engine.cancel();
        return;
      }
      HapticFeedback.lightImpact();
      _pulse.repeat(reverse: true);
      setState(() => _listening = true);
    } on DictationException catch (e) {
      _show(e.failure, language);
    } on Object {
      _show(DictationFailure.other, language);
    } finally {
      if (_alive) setState(() => _starting = false);
    }
  }

  void _onWords(String words, bool isFinal) {
    if (!_alive) return;
    final current = widget.controller.text;
    // The dentist typed in the field meanwhile: keep their text and stop dictating into it.
    if (current != (_written ?? _before + _after)) {
      _engine.stop();
      return;
    }
    final spoken = words.trim();
    if (spoken.isEmpty) return;
    _heardWords = true;
    final lead = _before.isEmpty || _before.trimRight().length < _before.length ? '' : ' ';
    final trail = _after.isEmpty || _after.startsWith(RegExp(r'\s')) ? '' : ' ';
    final head = '$_before$lead$spoken';
    final text = '$head$trail$_after';
    _written = text;
    widget.controller.value = TextEditingValue(
      text: text,
      selection: TextSelection.collapsed(offset: head.length),
    );
    widget.onChanged?.call(text);
  }

  void _onDone() {
    if (!_alive) return;
    _pulse
      ..stop()
      ..reset();
    setState(() => _listening = false);
  }

  void _onError(DictationFailure failure) {
    _onDone();
    // Recognisers report «no match» after a pause even when words came through.
    if (failure == DictationFailure.noSpeech && _heardWords) return;
    _show(failure, ref.read(dictationLanguageSettingProvider));
  }

  void _show(DictationFailure failure, DictationLanguage language) {
    if (!_alive) return;
    ScaffoldMessenger.maybeOf(context)
      ?..hideCurrentSnackBar()
      ..showSnackBar(SnackBar(content: Text(dictationMessage(failure, language))));
  }

  @override
  Widget build(BuildContext context) {
    if (!_engine.isSupported) return const SizedBox.shrink();
    final language = ref.watch(dictationLanguageSettingProvider);
    final active = _listening || _starting;
    return Row(
      mainAxisSize: MainAxisSize.min,
      children: [
        Semantics(
          button: true,
          label: 'لغة الإملاء: ${language.name}. اضغط للتبديل إلى ${language.other.name}',
          excludeSemantics: true,
          child: InkWell(
            key: const Key('dictation-language'),
            borderRadius: BorderRadius.circular(8),
            onTap: active
                ? null
                : () {
                    HapticFeedback.selectionClick();
                    ref.read(dictationLanguageSettingProvider.notifier).toggle();
                  },
            child: Container(
              constraints: const BoxConstraints(minWidth: 34, minHeight: 34),
              alignment: Alignment.center,
              padding: const EdgeInsets.symmetric(horizontal: 6),
              decoration: BoxDecoration(
                border: Border.all(color: AppColors.line2),
                borderRadius: BorderRadius.circular(8),
              ),
              child: Text(
                language.short,
                style: TextStyle(fontSize: 12.5, fontWeight: FontWeight.w700, color: active ? AppColors.faint : AppColors.ink2),
              ),
            ),
          ),
        ),
        const SizedBox(width: 4),
        Semantics(
          button: true,
          toggled: _listening,
          label: _listening ? 'إيقاف الإملاء الصوتي' : 'إملاء صوتي ب${language.name}',
          excludeSemantics: true,
          child: AnimatedBuilder(
            animation: _pulse,
            builder: (context, child) => DecoratedBox(
              decoration: BoxDecoration(
                shape: BoxShape.circle,
                boxShadow: _listening
                    ? [BoxShadow(color: AppColors.red600.withValues(alpha: 0.35), blurRadius: 4 + 10 * _pulse.value, spreadRadius: 1 + 3 * _pulse.value)]
                    : null,
              ),
              child: child,
            ),
            child: IconButton(
              key: const Key('dictation-mic'),
              tooltip: _listening ? 'إيقاف الإملاء' : 'إملاء صوتي',
              onPressed: _starting ? null : _toggle,
              style: IconButton.styleFrom(
                backgroundColor: _listening ? AppColors.red600 : AppColors.teal50,
                foregroundColor: _listening ? Colors.white : AppColors.teal700,
              ),
              icon: _starting
                  ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2))
                  : Icon(_listening ? LucideIcons.square : LucideIcons.mic, size: 20),
            ),
          ),
        ),
      ],
    );
  }
}

/// What the dentist reads when dictation cannot start or stops on an error.
String dictationMessage(DictationFailure failure, DictationLanguage language) => switch (failure) {
  DictationFailure.permissionDenied => 'الإملاء الصوتي يحتاج إذن الميكروفون والتعرّف على الكلام. فعّلهما لتطبيق DentLegal من إعدادات الجهاز، أو اكتب النص.',
  DictationFailure.recognizerUnavailable => 'الإملاء الصوتي غير متاح على هذا الجهاز. اكتب النص بدلًا منه.',
  DictationFailure.languageUnavailable => 'الإملاء ب${language.name} غير متاح على هذا الجهاز. أضف اللغة من إعدادات لوحة المفاتيح والإملاء، أو بدّل اللغة.',
  DictationFailure.noSpeech => 'لم نلتقط كلامًا. اضغط الميكروفون وتحدّث بوضوح.',
  DictationFailure.other => 'تعذّر الإملاء الصوتي. حاول مرة أخرى أو اكتب النص.',
};
