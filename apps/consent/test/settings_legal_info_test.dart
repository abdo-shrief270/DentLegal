import 'package:dental_consent/features/auth/data/fake_auth_repository.dart';
import 'package:dl_core/legal/legal_info.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import 'support/app_harness.dart';

/// Settings shows the approving lawyer and the commercial registration, as Saudi rules require, with links to the
/// privacy policy and terms, in both languages.
void main() {
  setUp(() => SharedPreferences.setMockInitialValues({}));

  testWidgets('settings shows the lawyer, the commercial registration and the legal links', (tester) async {
    final c = makeContainer();
    await startApp(tester, c);
    await signIn(tester, FakeAuthRepository.demoPhone, FakeAuthRepository.demoPassword);
    await waitFor(tester, find.text('الإعدادات'));
    await tester.tap(find.text('الإعدادات'));
    await waitFor(tester, find.byKey(const Key('settings-language')));
    await tester.pump(const Duration(seconds: 1));

    final page = find.descendant(of: find.byKey(const Key('settings-list')), matching: find.byType(Scrollable)).first;
    final lawyer = find.byKey(const Key('settings-lawyer'));
    await tester.scrollUntilVisible(lawyer, 300, scrollable: page);
    expect(find.descendant(of: lawyer, matching: find.text('المحامي المعتمد')), findsOneWidget);
    expect(find.descendant(of: lawyer, matching: find.textContaining(LegalInfo.lawyerName)), findsOneWidget);
    expect(find.descendant(of: lawyer, matching: find.textContaining(LegalInfo.lawyerLicence)), findsOneWidget);
    expect(find.byKey(const Key('settings-privacy')), findsOneWidget);
    expect(find.byKey(const Key('settings-terms')), findsOneWidget);

    final footer = find.byKey(const Key('settings-legal-footer'));
    await tester.scrollUntilVisible(footer, 300, scrollable: page);
    final ar = tester.widget<Text>(footer).data!;
    expect(ar, contains('سجل تجاري رقم'));
    expect(ar, contains(LegalInfo.crHolder));
    expect(ar, contains(LegalInfo.crNumber));

    // In English the labels change; the registered names stay as registered.
    await tester.drag(page, const Offset(0, 3000)); // back to the top, the app bar clear of the switch
    await tester.pump(const Duration(seconds: 1));
    await tester.tap(find.byKey(const Key('language-en')));
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 300));
    await waitFor(tester, find.text('Settings'));
    await tester.scrollUntilVisible(footer, 300, scrollable: page);
    expect(tester.widget<Text>(footer).data, contains('commercial registration no.'));
    expect(find.text('Approving lawyer'), findsOneWidget);
  });
}
