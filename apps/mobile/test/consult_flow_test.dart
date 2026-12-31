import 'package:dentlegal/app_overrides.dart';
import 'package:dentlegal/features/auth/data/fake_auth_repository.dart';
import 'package:dl_core/security/app_lock.dart';
import 'package:dl_core/security/biometrics.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'flows/consult_flow.dart';

class _NoBiometrics implements Biometrics {
  @override
  Future<bool> available() async => false;

  @override
  Future<bool> authenticate(String reason) async => false;
}

/// The §6.8 critical path on the fake repositories, in CI. The same flow runs on a device against staging
/// (integration_test/consult_flow_test.dart).
void main() {
  testWidgets('sign in with phone and password, ask the consultant, open a cited source', (tester) async {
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
    await runConsultFlow(tester, const ConsultFlowInput(login: FakeAuthRepository.demoPhone, password: FakeAuthRepository.demoPassword));
  });
}
