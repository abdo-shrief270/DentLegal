import 'package:dentlegal/app_overrides.dart';
import 'package:dentlegal/features/auth/domain/auth_models.dart';
import 'package:dentlegal/features/auth/presentation/auth_controller.dart';
import 'package:dl_core/security/app_lock.dart';
import 'package:dl_core/security/biometrics.dart';
import 'package:dl_core/security/idle_sign_out.dart';
import 'package:dl_core/session/app_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _Bio implements Biometrics {
  final reasons = <String>[];

  @override
  Future<bool> available() async => true;

  @override
  Future<bool> authenticate(String reason) async {
    reasons.add(reason);
    return true;
  }
}

class _SignedIn extends AuthController {
  @override
  Session? build() => const Session(
    phone: '551234417',
    profile: DentistProfile(name: 'د. تجريبي', specialty: 'عام', city: 'جدة', facility: 'عيادة'),
  );

  @override
  Future<void> logout() async => state = null;
}

/// dl_core's lock and idle sign-out see DentLegal's [AuthController] through [dentLegalOverrides].
void main() {
  ProviderContainer make(_Bio bio) {
    final c = ProviderContainer(
      overrides: [
        ...dentLegalOverrides,
        authControllerProvider.overrideWith(_SignedIn.new),
        biometricsProvider.overrideWithValue(bio),
        lockSettingsProvider.overrideWithValue(MemoryLockSettings()),
      ],
    );
    addTearDown(c.dispose);
    return c;
  }

  test('the session follows the auth controller, and the OTP fallback logs out', () async {
    final bio = _Bio();
    final c = make(bio);
    expect(c.read(appSessionProvider).isSignedIn, isTrue);

    await c.read(appLockProvider.notifier).init();
    expect(c.read(appLockProvider).locked, isTrue);
    await c.read(appLockProvider.notifier).unlock();
    expect(bio.reasons.single, 'افتح DentLegal');

    await c.read(appLockProvider.notifier).signInInstead();
    expect(c.read(authControllerProvider), isNull);
    expect(c.read(appSessionProvider).isSignedIn, isFalse);
  });

  testWidgets('the idle sign-out logs the dentist out', (tester) async {
    final c = make(_Bio());
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          builder: (context, child) => IdleSignOut(enabled: true, child: child!),
          home: const Scaffold(body: Text('ملفاتي')),
        ),
      ),
    );
    await tester.pump(IdleSignOut.defaultTimeout);
    await tester.pump();
    expect(c.read(authControllerProvider), isNull);
    expect(find.textContaining('سُجّل خروجك تلقائيًا'), findsOneWidget);
  });
}
