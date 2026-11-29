import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:integration_test/integration_test.dart';

import '../test/flows/consult_flow.dart';

/// The §6.8 integration test on an emulator or phone against staging (real API, real plugins):
///
///   flutter test integration_test --flavor staging \
///     --dart-define=MOCK_DATA=false --dart-define=API_BASE_URL=https://api.staging.example.com \
///     --dart-define=E2E_PHONE=5XXXXXXXX --dart-define=E2E_CODE=XXXXXX [--dart-define=E2E_QUESTION=…]
///
/// E2E_PHONE / E2E_CODE: staging's fixed-code test number (OTP_REVIEW_PHONE / OTP_REVIEW_CODE), whose dentist has a
/// completed profile. Without them the test runs on the fake data with its demo number.
const _phone = String.fromEnvironment('E2E_PHONE', defaultValue: '551234417');
const _code = String.fromEnvironment('E2E_CODE', defaultValue: '123456');
const _question = String.fromEnvironment('E2E_QUESTION', defaultValue: 'هل يجوز لي الإفصاح عن معلومات ملف المريض عند الرد على شكوى قدّمها ضدي؟');

void main() {
  IntegrationTestWidgetsFlutterBinding.ensureInitialized();

  testWidgets('sign in with the OTP, ask the consultant, open a cited source', (tester) async {
    final container = ProviderContainer();
    addTearDown(container.dispose);
    await startApp(tester, container);
    await runConsultFlow(tester, const ConsultFlowInput(phone: _phone, code: _code, question: _question));
  });
}
