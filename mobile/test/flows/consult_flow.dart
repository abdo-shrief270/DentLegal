import 'package:dentlegal/app.dart';
import 'package:dentlegal/core/security/app_lock.dart';
import 'package:dentlegal/features/auth/presentation/auth_controller.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// The critical dentist path (PROJECT1_PLAN.md §6.8): sign in with the OTP → consultant → ask → answer with a cited
/// source → the source's text. Shared by the widget test on fake data (CI) and the device test against staging.
class ConsultFlowInput {
  const ConsultFlowInput({required this.phone, required this.code, this.question});

  /// The national number without +966, e.g. 551234417.
  final String phone;
  final String code;

  /// Typed into the chat; null taps the first suggested question.
  final String? question;
}

/// Pumps until [finder] matches, in real time on a device and in fake time in widget tests.
Future<void> waitFor(WidgetTester tester, Finder finder, {Duration timeout = const Duration(seconds: 60)}) async {
  final end = DateTime.now().add(timeout);
  for (var i = 0; ; i++) {
    await tester.pump(const Duration(milliseconds: 200));
    if (finder.evaluate().isNotEmpty) return;
    // Fake time advances 200 ms per pump; on a device the wall clock decides.
    if (i > timeout.inMilliseconds ~/ 200 && DateTime.now().isAfter(end)) {
      final texts = find.byType(Text).evaluate().map((e) => (e.widget as Text).data).whereType<String>().take(12).join(' | ');
      throw TestFailure('Timed out waiting for $finder. On screen: $texts');
    }
  }
}

Future<void> startApp(WidgetTester tester, ProviderContainer container) async {
  await container.read(authControllerProvider.notifier).restore();
  await container.read(appLockProvider.notifier).init();
  await tester.pumpWidget(UncontrolledProviderScope(container: container, child: const DentLegalApp()));
}

Future<void> runConsultFlow(WidgetTester tester, ConsultFlowInput input) async {
  // Onboarding → login.
  await waitFor(tester, find.text('تسجيل الدخول'));
  await tester.tap(find.text('تسجيل الدخول'));
  await waitFor(tester, find.text('إرسال رمز التحقق'));

  await tester.pump(const Duration(seconds: 1)); // let the page transition finish
  await tester.enterText(find.byType(TextField).last, input.phone);
  await tester.pump();
  await tester.tap(find.text('إرسال رمز التحقق'));
  await waitFor(tester, find.text('تحقق ودخول'));

  await tester.pump(const Duration(seconds: 1)); // the login page stays on stage until the transition ends
  await tester.enterText(find.byType(TextField).last, input.code);
  await tester.pump();
  // The screen submits a complete code by itself; tap only if it is still waiting.
  if (find.text('تحقق ودخول').evaluate().isNotEmpty) await tester.tap(find.text('تحقق ودخول'));

  // Home → «استشارة قانونية».
  await waitFor(tester, find.text('استشارة قانونية'));
  await tester.tap(find.text('استشارة قانونية'));
  await waitFor(tester, find.text('المستشار القانوني الذكي'));

  if (input.question == null) {
    final suggestions = find.byWidgetPredicate((w) => w is OutlinedButton);
    await waitFor(tester, suggestions);
    await tester.tap(suggestions.first);
  } else {
    await tester.enterText(find.widgetWithText(TextField, 'اكتب سؤالك النظامي…'), input.question!);
    await tester.tap(find.byTooltip('إرسال'));
  }

  // The answer cites at least one source; its text opens in a sheet.
  final chip = find.byWidgetPredicate((w) => w.runtimeType.toString() == 'CitationChip');
  await waitFor(tester, chip, timeout: const Duration(seconds: 120));
  await tester.ensureVisible(chip.first);
  await tester.tap(chip.first);
  await waitFor(tester, find.text('النص من قاعدة المعرفة المفهرسة (الإصدار الساري).'));
}
