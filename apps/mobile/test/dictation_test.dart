import 'package:dentlegal/core/dictation/device_dictation_engine.dart';
import 'package:dentlegal/core/dictation/dictation_engine.dart';
import 'package:dentlegal/core/widgets/dictation_button.dart';
import 'package:dentlegal/features/consult/presentation/consult_controller.dart';
import 'package:dentlegal/features/consult/presentation/widgets/consult_chat.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// A recogniser driven by the test: it records each listen and lets the test deliver words, the end and errors.
class FakeDictationEngine implements DictationEngine {
  FakeDictationEngine({this.isSupported = true, this.startFailure});

  @override
  final bool isSupported;

  /// Thrown by [listen] instead of starting.
  DictationFailure? startFailure;

  final languages = <DictationLanguage>[];
  int stops = 0;
  int cancels = 0;
  void Function(String words, bool isFinal)? _onWords;
  VoidCallback? _onDone;
  void Function(DictationFailure failure)? _onError;

  bool get listening => _onWords != null;

  @override
  Future<void> prepare() async {
    if (startFailure != null) throw DictationException(startFailure!);
  }

  @override
  Future<void> listen({
    required DictationLanguage language,
    required void Function(String words, bool isFinal) onWords,
    required VoidCallback onDone,
    required void Function(DictationFailure failure) onError,
  }) async {
    await prepare();
    languages.add(language);
    _onWords = onWords;
    _onDone = onDone;
    _onError = onError;
  }

  void words(String text, {bool isFinal = false}) {
    _onWords!(text, isFinal);
    if (isFinal) done();
  }

  void done() {
    final d = _onDone;
    _onWords = null;
    _onDone = null;
    _onError = null;
    d?.call();
  }

  void fail(DictationFailure failure) {
    final e = _onError;
    _onWords = null;
    _onDone = null;
    _onError = null;
    e?.call(failure);
  }

  @override
  Future<void> stop() async {
    stops++;
  }

  @override
  Future<void> cancel() async {
    cancels++;
    done();
  }
}

void main() {
  late FakeDictationEngine engine;
  late TextEditingController text;
  late List<String> changes;

  setUp(() {
    engine = FakeDictationEngine();
    text = TextEditingController();
    changes = [];
  });
  tearDown(() => text.dispose());

  Future<void> pumpField(WidgetTester tester, {String initial = ''}) async {
    text.text = initial;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dictationEngineProvider.overrideWithValue(engine)],
        child: MaterialApp(
          home: Directionality(
            textDirection: TextDirection.rtl,
            child: Scaffold(
              body: Column(
                children: [
                  TextField(key: const Key('field'), controller: text, onChanged: changes.add),
                  DictationButton(controller: text, onChanged: changes.add),
                ],
              ),
            ),
          ),
        ),
      ),
    );
  }

  Future<void> tapMic(WidgetTester tester) async {
    await tester.tap(find.byKey(const Key('dictation-mic')));
    await tester.pump();
  }

  testWidgets('hidden where the platform has no recogniser', (tester) async {
    engine = FakeDictationEngine(isSupported: false);
    await pumpField(tester);
    expect(find.byKey(const Key('dictation-mic')), findsNothing);
    expect(find.byKey(const Key('dictation-language')), findsNothing);
  });

  testWidgets('listens in Arabic by default, shows partial words live and appends the final text after a space', (tester) async {
    await pumpField(tester, initial: 'راجع المريض');
    await tapMic(tester);
    expect(engine.languages, [DictationLanguage.arabic]);
    expect(find.bySemanticsLabel('إيقاف الإملاء الصوتي'), findsOneWidget);

    engine.words('بعد');
    await tester.pump();
    expect(text.text, 'راجع المريض بعد');

    engine.words('بعد أسبوع من الزراعة', isFinal: true);
    await tester.pump();
    expect(text.text, 'راجع المريض بعد أسبوع من الزراعة');
    expect(text.selection.baseOffset, text.text.length);
    expect(changes.last, text.text);
    expect(find.bySemanticsLabel('إملاء صوتي بالعربية'), findsOneWidget);

    // The text stays editable.
    await tester.enterText(find.byKey(const Key('field')), '${text.text}.');
    expect(changes.last, 'راجع المريض بعد أسبوع من الزراعة.');
  });

  testWidgets('inserts at the cursor', (tester) async {
    await pumpField(tester, initial: 'قبل بعد');
    text.selection = const TextSelection.collapsed(offset: 4);
    await tapMic(tester);
    engine.words('وسط', isFinal: true);
    await tester.pump();
    expect(text.text, 'قبل وسط بعد');
  });

  testWidgets('a second tap stops listening', (tester) async {
    await pumpField(tester);
    await tapMic(tester);
    await tapMic(tester);
    expect(engine.stops, 1);
  });

  testWidgets('the toggle switches to English and the listen gets it', (tester) async {
    await pumpField(tester);
    expect(find.text('ع'), findsOneWidget);
    await tester.tap(find.byKey(const Key('dictation-language')));
    await tester.pump();
    expect(find.text('EN'), findsOneWidget);
    await tapMic(tester);
    expect(engine.languages, [DictationLanguage.english]);
    engine.words('Numbness after the implant', isFinal: true);
    await tester.pump();
    expect(text.text, 'Numbness after the implant');
  });

  testWidgets('a refused permission says how to allow it', (tester) async {
    engine.startFailure = DictationFailure.permissionDenied;
    await pumpField(tester);
    await tapMic(tester);
    await tester.pump();
    expect(find.text(dictationMessage(DictationFailure.permissionDenied, DictationLanguage.arabic)), findsOneWidget);
    expect(find.textContaining('إعدادات الجهاز'), findsOneWidget);
    expect(text.text, isEmpty);
  });

  testWidgets('a language without a model on the device is named in the message', (tester) async {
    await pumpField(tester);
    await tester.tap(find.byKey(const Key('dictation-language')));
    await tester.pump();
    await tapMic(tester);
    engine.fail(DictationFailure.languageUnavailable);
    await tester.pump();
    expect(find.textContaining('الإملاء بالإنجليزية غير متاح'), findsOneWidget);
  });

  testWidgets('«no match» after words came through is not an error', (tester) async {
    await pumpField(tester);
    await tapMic(tester);
    engine.words('ألم');
    engine.fail(DictationFailure.noSpeech);
    await tester.pump();
    expect(find.byType(SnackBar), findsNothing);
    expect(text.text, 'ألم');
  });

  testWidgets('typing while listening stops dictation and keeps the typed text', (tester) async {
    await pumpField(tester);
    await tapMic(tester);
    engine.words('ألم');
    await tester.pump();
    text.text = 'نص آخر';
    engine.words('ألم شديد');
    await tester.pump();
    expect(text.text, 'نص آخر');
    expect(engine.stops, 1);
  });

  testWidgets('leaving the screen while listening cancels', (tester) async {
    await pumpField(tester);
    await tapMic(tester);
    await tester.pumpWidget(const SizedBox());
    expect(engine.cancels, 1);
  });

  testWidgets('the consultant: a dictated question is sent as typed', (tester) async {
    final asked = <String>[];
    await tester.pumpWidget(
      ProviderScope(
        overrides: [dictationEngineProvider.overrideWithValue(engine)],
        child: MaterialApp(
          home: Scaffold(
            body: ConsultChat(
              state: const ConsultState(),
              greeting: 'مرحبًا',
              hint: 'اكتب سؤالك',
              onAsk: (q) async => asked.add(q),
              onRate: (_, _, _) async {},
            ),
          ),
        ),
      ),
    );
    await tapMic(tester);
    engine.words('ما مدة التقادم في الشكاوى الطبية؟', isFinal: true);
    await tester.pump();
    await tester.tap(find.byTooltip('إرسال'));
    await tester.pump();
    expect(asked, ['ما مدة التقادم في الشكاوى الطبية؟']);
  });

  group('locale', () {
    test('Arabic prefers ar-SA, then any Arabic, then asks for ar-SA as is', () {
      expect(DictationLanguage.arabic.pickLocale(['en-US', 'ar-EG', 'ar_SA']), 'ar_SA');
      expect(DictationLanguage.arabic.pickLocale(['en-US', 'ar-EG']), 'ar-EG');
      expect(DictationLanguage.arabic.pickLocale(['en-US']), 'ar-SA');
      expect(DictationLanguage.arabic.pickLocale([]), 'ar-SA');
    });

    test('English prefers en-US, then en-GB, then any English', () {
      expect(DictationLanguage.english.pickLocale(['en-GB', 'en-US']), 'en-US');
      expect(DictationLanguage.english.pickLocale(['ar-SA', 'en_GB']), 'en_GB');
      expect(DictationLanguage.english.pickLocale(['en-AU']), 'en-AU');
      expect(DictationLanguage.english.pickLocale(['arn-CL']), 'en-US');
    });
  });

  test('plugin error codes map to the messages', () {
    expect(DeviceDictationEngine.failureFor('error_permission'), DictationFailure.permissionDenied);
    expect(DeviceDictationEngine.failureFor('error_speech_recognizer_request_not_authorized'), DictationFailure.permissionDenied);
    expect(DeviceDictationEngine.failureFor('error_language_unavailable'), DictationFailure.languageUnavailable);
    expect(DeviceDictationEngine.failureFor('error_assets_not_installed'), DictationFailure.languageUnavailable);
    expect(DeviceDictationEngine.failureFor('error_no_match'), DictationFailure.noSpeech);
    expect(DeviceDictationEngine.failureFor('error_speech_recognizer_disabled'), DictationFailure.recognizerUnavailable);
    expect(DeviceDictationEngine.failureFor('error_unknown (7)'), DictationFailure.other);
  });
}
