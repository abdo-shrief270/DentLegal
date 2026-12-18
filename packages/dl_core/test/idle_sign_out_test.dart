import 'package:dl_core/security/idle_sign_out.dart';
import 'package:dl_core/session/app_session.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'fake_session.dart';

/// The dentist web app signs out after a stretch without mouse or keyboard activity (the browser's stand-in for the
/// biometric lock); activity resets the count.
void main() {
  const timeout = Duration(minutes: 30);
  const tick = Duration(minutes: 1);

  Future<FakeSession> start(WidgetTester tester, {bool enabled = true}) async {
    final session = FakeSession();
    final c = ProviderContainer(overrides: [appSessionProvider.overrideWithValue(session)]);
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
    return session;
  }

  testWidgets('signs out after the idle timeout and says why', (tester) async {
    final session = await start(tester);
    await tester.pump(timeout - tick);
    expect(session.isSignedIn, isTrue);

    await tester.pump(tick);
    await tester.pump();
    expect(session.isSignedIn, isFalse);
    expect(find.textContaining('سُجّل خروجك تلقائيًا'), findsOneWidget);
  });

  testWidgets('a click or a key press starts the count again', (tester) async {
    final session = await start(tester);
    await tester.pump(timeout - tick * 2);
    await tester.tap(find.text('ملفاتي'));
    await tester.pump(timeout - tick * 2);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump(timeout - tick * 2);
    expect(session.isSignedIn, isTrue);
  });

  testWidgets('off on the phone, where the biometric lock covers it', (tester) async {
    final session = await start(tester, enabled: false);
    await tester.pump(timeout * 2);
    expect(session.isSignedIn, isTrue);
  });
}
