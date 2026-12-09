import 'package:dentlegal/core/security/idle_sign_out.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:dentlegal/features/auth/domain/auth_models.dart';
import 'package:dentlegal/features/auth/presentation/auth_controller.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

class _SignedIn extends AuthController {
  @override
  Session? build() => const Session(phone: '500000001');

  @override
  Future<void> logout() async => state = null;
}

/// The dentist web app signs out after a stretch without mouse or keyboard activity (the browser's stand-in for the
/// biometric lock); activity resets the count.
void main() {
  const timeout = Duration(minutes: 30);
  const tick = Duration(minutes: 1);

  Future<ProviderContainer> start(WidgetTester tester, {bool enabled = true}) async {
    final c = ProviderContainer(overrides: [authControllerProvider.overrideWith(_SignedIn.new)]);
    addTearDown(c.dispose);
    await tester.pumpWidget(
      UncontrolledProviderScope(
        container: c,
        child: MaterialApp(
          builder: (context, child) => IdleSignOut(enabled: enabled, child: child!),
          home: const Scaffold(body: Center(child: Text('ملفاتي'))),
        ),
      ),
    );
    return c;
  }

  testWidgets('signs out after the idle timeout and says why', (tester) async {
    final c = await start(tester);
    await tester.pump(timeout - tick);
    expect(c.read(authControllerProvider), isNotNull);

    await tester.pump(tick);
    await tester.pump();
    expect(c.read(authControllerProvider), isNull);
    expect(find.textContaining('سُجّل خروجك تلقائيًا'), findsOneWidget);
  });

  testWidgets('a click or a key press starts the count again', (tester) async {
    final c = await start(tester);
    await tester.pump(timeout - tick * 2);
    await tester.tap(find.text('ملفاتي'));
    await tester.pump(timeout - tick * 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump(timeout - tick * 2);
    expect(c.read(authControllerProvider), isNotNull);
  });

  testWidgets('off on the phone, where the biometric lock covers it', (tester) async {
    final c = await start(tester, enabled: false);
    await tester.pump(timeout * 2);
    expect(c.read(authControllerProvider), isNotNull);
  });
}
