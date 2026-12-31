import 'package:dentlegal/app_overrides.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/flows/consult_flow.dart';

/// The §6.8 integration test on an emulator or phone against staging (real API, real plugins):
///
///   flutter test integration_test --flavor staging \
///     --dart-define=MOCK_DATA=false --dart-define=API_BASE_URL=https://api.staging.example.com \
///     --dart-define=E2E_LOGIN=05XXXXXXXX --dart-define=E2E_PASSWORD=… [--dart-define=E2E_QUESTION=…]
///
/// E2E_LOGIN / E2E_PASSWORD: a test dentist account (phone or email) whose profile is complete, activated once from
/// the admin portal. Without them the test runs on the fake data with its demo account.
const _login = String.fromEnvironment('E2E_LOGIN', defaultValue: '551234417');
const _password = String.fromEnvironment('E2E_PASSWORD', defaultValue: 'Demo-pass-2026');
const _question = String.fromEnvironment('E2E_QUESTION', defaultValue: 'هل يجوز لي الإفصاح عن معلومات ملف المريض عند الرد على شكوى قدّمها ضدي؟');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign in with phone and password, ask the consultant, open a cited source', (tester) async {
    final container = ProviderContainer(overrides: dentLegalOverrides);
    addTearDown(container.dispose);
    await startApp(tester, container);
    await runConsultFlow(tester, const ConsultFlowInput(login: _login, password: _password, question: _question));
  });
}
