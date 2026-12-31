import 'package:dentlegal/app_overrides.dart';
import 'package:dentlegal/features/auth/data/fake_auth_repository.dart';
import 'package:dl_core/legal/legal_info.dart';
import 'package:dl_core/security/app_lock.dart';
import 'package:dl_core/security/biometrics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'flows/consult_flow.dart';

class _NoBiometrics implements Biometrics {
  @override
  Future<bool> available() async => false;

  @override
  Future<bool> authenticate(String reason) async => false;
}

/// «حسابي» shows the approving lawyer and the commercial registration, as Saudi rules require, and links the
/// privacy policy and terms instead of a "coming soon" message.
void main() {
  testWidgets('the account page shows the lawyer, the commercial registration and the legal links', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 932));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final container = ProviderContainer(
      overrides: [
        ...dentLegalOverrides,
        biometricsProvider.overrideWithValue(_NoBiometrics()),
        lockSettingsProvider.overrideWithValue(MemoryLockSettings(false)),
      ],
    );
    addTearDown(container.dispose);
    await startApp(tester, container);

    await waitFor(tester, find.text('تسجيل الدخول'));
    await tester.tap(find.text('تسجيل الدخول'));
    await waitFor(tester, find.text('لديّ رمز تفعيل'));
    await tester.pump(const Duration(seconds: 1));
    final fields = find.byType(TextField);
    await tester.enterText(fields.at(fields.evaluate().length - 2), FakeAuthRepository.demoPhone);
    await tester.enterText(fields.last, FakeAuthRepository.demoPassword);
    await tester.pump();
    await tester.tap(find.widgetWithText(FilledButton, 'دخول'));

    await waitFor(tester, find.text('حسابي'));
    await tester.tap(find.text('حسابي').last);
    await waitFor(tester, find.text('الرصيد'));
    await tester.pump(const Duration(seconds: 1)); // let the tab switch finish
    final page = find.ancestor(of: find.text('الرصيد'), matching: find.byType(Scrollable)).first;
    final lawyer = find.byKey(const Key('account-lawyer'));
    await tester.scrollUntilVisible(lawyer, 300, scrollable: page);
    expect(find.descendant(of: lawyer, matching: find.textContaining(LegalInfo.lawyerName)), findsOneWidget);
    expect(find.descendant(of: lawyer, matching: find.textContaining(LegalInfo.lawyerLicence)), findsOneWidget);

    final footer = find.byKey(const Key('account-legal-footer'));
    await tester.scrollUntilVisible(footer, 300, scrollable: page);
    final text = tester.widget<Text>(footer).data!;
    expect(text, contains(LegalInfo.crNumber));
    expect(text, contains('سجل تجاري'));
    expect(text, isNot(contains('0.1.0')));

    expect(find.textContaining('تُضاف الصفحة'), findsNothing);
  });
}
