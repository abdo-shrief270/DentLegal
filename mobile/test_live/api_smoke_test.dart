// Live smoke test of the HTTP layer against a running Laravel API with the demo seeder (synthetic data only).
// Not part of `flutter test`; run it on purpose:
//   php artisan migrate:fresh --seed && php artisan db:seed --class=DemoSeeder && php artisan serve --port=8123
//   flutter test test_live --dart-define=API_BASE_URL=http://127.0.0.1:8123
// The demo seeder gives the demo dentist (0551234417) the password Demo-pass-2026.
import 'dart:io';

import 'package:dentlegal/core/api/api_client.dart';
import 'package:dentlegal/core/api/token_store.dart';
import 'package:dentlegal/features/auth/data/http_auth_repository.dart';
import 'package:dentlegal/features/cases/data/http_cases_repository.dart';
import 'package:dentlegal/features/cases/domain/case_models.dart';
import 'package:flutter_test/flutter_test.dart';

const baseUrl = String.fromEnvironment('API_BASE_URL');
void main() {
  test('sign in, read the profile, create a case with a document, list cases', () async {
    final tokens = MemoryTokenStore();
    final api = ApiClient(tokens: tokens, baseUrl: baseUrl);
    final auth = HttpAuthRepository(api, tokens, platform: 'android');
    final cases = HttpCasesRepository(api);

    final session = await auth.login('0551234417', 'Demo-pass-2026');
    expect(await tokens.read(), isNotNull);
    expect(session.profile, isNotNull);
    expect((await auth.restore())?.phone, session.phone);

    final pdf = File('${Directory.systemTemp.path}/dentlegal-smoke.pdf')..writeAsStringSync('%PDF-1.7\n% synthetic smoke-test letter\n%%EOF');
    final created = await cases.createCase(
      NewCaseInput(
        caseType: CaseType.complaint,
        authority: 'الشؤون الصحية بجدة',
        complaintNo: 'SMOKE-1',
        receivedOn: DateTime.now().subtract(const Duration(days: 3)),
        title: 'اختبار تكامل التطبيق',
        procedure: 'خلع ضرس',
        procedureDate: DateTime.now().subtract(const Duration(days: 20)),
        patientCode: 'P-SMOKE',
        claimType: ClaimType.unknown,
        facts: 'وقائع تجريبية لاختبار التكامل بين التطبيق والخادم، جوال المريض 0551112233.',
      ),
    );
    expect(created.code, startsWith('DL-'));
    await cases.uploadDocument(
      created.id,
      CaseDocument(
        id: 'local-1',
        ref: '',
        name: 'letter.pdf',
        kind: DocumentKind.complaintLetter,
        pages: 1,
        sizeLabel: '1 ك.ب',
        bytes: pdf.readAsBytesSync(),
        mime: 'application/pdf',
      ),
    );
    expect((await cases.getCase(created.id)).documents.single.kind, DocumentKind.complaintLetter);
    expect(created.facts, isNot(contains('0551112233')), reason: 'facts are pattern-masked before storage');

    final list = await cases.listCases();
    expect(list.map((c) => c.id), contains(created.id));

    await auth.logout();
    expect(await tokens.read(), isNull);
  });
}
