import 'package:dl_core/config/core_config.dart';
import 'package:dl_core/security/app_lock.dart';
import 'package:dl_core/security/biometrics.dart';
import 'package:dl_core/session/app_session.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'fake_session.dart';

class _Bio implements Biometrics {
  bool ok = true;
  int prompts = 0;
  final reasons = <String>[];

  @override
  Future<bool> available() async => true;

  @override
  Future<bool> authenticate(String reason) async {
    prompts++;
    reasons.add(reason);
    return ok;
  }
}

/// Biometric lock rules (PROJECT1_PLAN.md §6.6, S5.4).
void main() {
  late _Bio bio;
  late ProviderContainer c;
  late FakeSession session;
  var clock = DateTime(2026, 11, 23, 10);

  ProviderContainer make({bool enabled = true, bool signedIn = true, CoreConfig config = const CoreConfig()}) {
    bio = _Bio();
    session = FakeSession(signedIn: signedIn);
    final container = ProviderContainer(
      overrides: [
        biometricsProvider.overrideWithValue(bio),
        lockSettingsProvider.overrideWithValue(MemoryLockSettings(enabled)),
        appSessionProvider.overrideWithValue(session),
        coreConfigProvider.overrideWithValue(config),
      ],
    );
    container.read(appLockProvider.notifier).now = () => clock;
    addTearDown(container.dispose);
    return container;
  }

  test('a signed-in cold start is locked until the biometric succeeds', () async {
    c = make();
    await c.read(appLockProvider.notifier).init();
    expect(c.read(appLockProvider).locked, isTrue);

    bio.ok = false;
    expect(await c.read(appLockProvider.notifier).unlock(), isFalse);
    expect(c.read(appLockProvider).locked, isTrue);

    bio.ok = true;
    expect(await c.read(appLockProvider.notifier).unlock(), isTrue);
    expect(c.read(appLockProvider).locked, isFalse);
  });

  test('it locks again only after 5 minutes in the background', () async {
    c = make();
    final lock = c.read(appLockProvider.notifier);
    await lock.init();
    await lock.unlock();

    lock.backgrounded();
    clock = clock.add(const Duration(minutes: 4));
    lock.resumed();
    expect(c.read(appLockProvider).locked, isFalse);

    lock.backgrounded();
    clock = clock.add(const Duration(minutes: 5));
    lock.resumed();
    expect(c.read(appLockProvider).locked, isTrue);
  });

  test('no lock when switched off or signed out; the OTP fallback signs out', () async {
    c = make(enabled: false);
    await c.read(appLockProvider.notifier).init();
    expect(c.read(appLockProvider).locked, isFalse);

    c = make(signedIn: false);
    await c.read(appLockProvider.notifier).init();
    expect(c.read(appLockProvider).locked, isFalse);

    c = make();
    await c.read(appLockProvider.notifier).init();
    await c.read(appLockProvider.notifier).signInInstead();
    expect(c.read(appLockProvider).locked, isFalse);
    expect(session.isSignedIn, isFalse);
    expect(session.signOuts, 1);
  });

  test('turning the lock on needs a successful biometric', () async {
    c = make(enabled: false);
    final lock = c.read(appLockProvider.notifier);
    await lock.init();

    bio.ok = false;
    expect(await lock.setEnabled(true), isFalse);
    expect(c.read(appLockProvider).enabled, isFalse);

    bio.ok = true;
    expect(await lock.setEnabled(true), isTrue);
    expect(c.read(appLockProvider).enabled, isTrue);
    expect(bio.prompts, 2);
  });

  test('the biometric prompt names the app: DentLegal by default, another app by its config', () async {
    c = make();
    await c.read(appLockProvider.notifier).unlock();
    expect(bio.reasons.last, 'افتح DentLegal');

    c = make(
      config: const CoreConfig(keyPrefix: 'consent', appName: 'Dental Consent'),
    );
    await c.read(appLockProvider.notifier).unlock();
    expect(bio.reasons.last, 'افتح Dental Consent');
  });
}
