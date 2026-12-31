import 'package:dentlegal/app_overrides.dart';
import 'package:dentlegal/features/auth/data/fake_auth_repository.dart';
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

/// A new dentist activates with the admin's code and a password, then lands on profile completion. A wrong code
/// and a weak password are refused on the way.
void main() {
  testWidgets('activation code + new password signs a new dentist in', (tester) async {
    await tester.binding.setSurfaceSize(const Size(430, 1100));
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
    await tester.tap(find.text('لديّ رمز تفعيل'));
    await waitFor(tester, find.text('تفعيل ودخول'));
    await tester.pump(const Duration(seconds: 1));

    final fields = find.byType(TextField);
    final submit = find.widgetWithText(FilledButton, 'تفعيل ودخول');
    Future<void> fill(String code, String password) async {
      final n = fields.evaluate().length;
      await tester.enterText(fields.at(n - 4), '551110001');
      await tester.enterText(fields.at(n - 3), code);
      await tester.enterText(fields.at(n - 2), password);
      await tester.enterText(fields.at(n - 1), password);
      await tester.pump();
    }

    // A weak password keeps the button disabled.
    await fill(FakeAuthRepository.demoActivationCode, 'short1');
    expect(tester.widget<FilledButton>(submit).onPressed, isNull);

    // A wrong code is refused with the server's message.
    await fill('ABCD-2345', 'New-pass-2027');
    await tester.tap(submit);
    await waitFor(tester, find.textContaining('رمز التفعيل غير صحيح'));

    // The right code (any case) signs in and goes to profile completion.
    await fill(FakeAuthRepository.demoActivationCode.toLowerCase(), 'New-pass-2027');
    await tester.tap(submit);
    await waitFor(tester, find.text('إكمال الملف'));
  });
}
