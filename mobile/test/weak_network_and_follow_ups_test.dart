import 'package:dentlegal/features/case_wizard/presentation/wizard_controller.dart';
import 'package:dentlegal/features/cases/data/approved_pdf.dart';
import 'package:dentlegal/features/cases/data/fake_cases_repository.dart';
import 'package:dentlegal/features/cases/domain/case_models.dart';
import 'package:dentlegal/features/cases/presentation/cases_providers.dart';
import 'package:dentlegal/features/consult/data/fake_consult_repository.dart';
import 'package:dentlegal/features/consult/presentation/consult_controller.dart';
import 'package:dentlegal/features/credits/domain/credit_models.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

/// Upload retry in the case wizard, follow-up questions about a case with the answer shown as it is written, and the
/// approved response as a PDF. Synthetic data only.
void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('case wizard on a weak network', () {
    late _FlakyCases repo;
    late ProviderContainer c;

    setUp(() {
      repo = _FlakyCases();
      c = ProviderContainer(overrides: [casesRepositoryProvider.overrideWithValue(repo)]);
      c.listen(wizardControllerProvider, (_, _) {}); // keep the wizard alive between calls
    });
    tearDown(() => c.dispose());

    const a = CaseDocument(id: 'local-a', ref: '', name: 'letter.pdf', kind: DocumentKind.complaintLetter, pages: 1, sizeLabel: '1 ك.ب');
    const b = CaseDocument(id: 'local-b', ref: '', name: 'record.pdf', kind: DocumentKind.medicalRecord, pages: 3, sizeLabel: '2 ك.ب');

    void fill() => c
        .read(wizardControllerProvider.notifier)
        .update(
          (s) => s.copyWith(
            stage: CaseStage.reportStatement,
            authority: 'جهة تجريبية',
            receivedOn: DateTime(2026, 12, 1),
            complaintNo: '7/1448',
            title: 'قضية تجريبية',
            procedure: 'خلع',
            patientCode: 'P-0001',
            facts: 'وقائع تجريبية بالكامل لأغراض الاختبار فقط.',
            documents: [a, b],
          ),
        );

    test('a failed upload keeps the created case; the retry sends only what is left', () async {
      fill();
      repo.failUploadsOf = {'local-b'};
      final wizard = c.read(wizardControllerProvider.notifier);

      await expectLater(wizard.submit(), throwsA(isA<ApiError>()));
      var s = c.read(wizardControllerProvider);
      expect(s.created, isTrue);
      expect(s.uploaded, {'local-a'});
      expect(s.failedDocumentId, 'local-b');
      expect(s.pendingUploads, 1);

      wizard.removeDocument('local-a');
      expect(c.read(wizardControllerProvider).documents, hasLength(2), reason: 'an uploaded file stays');
      wizard.next();
      wizard.next();
      wizard.back();
      wizard.back();
      expect(c.read(wizardControllerProvider).step, 2, reason: 'the details are closed once the case exists');

      repo.failUploadsOf = {};
      final id = await wizard.submit();
      s = c.read(wizardControllerProvider);

      expect(id, s.caseId);
      expect(repo.created, 1, reason: 'no second case');
      expect(repo.uploads, ['local-a', 'local-b', 'local-b']);
      expect(repo.analysesStarted, 1);
      expect(s.failedDocumentId, isNull);
    });
  });

  group('questions about a case', () {
    test('the answer appears as it is written, then with its sources, and stays in the thread', () async {
      final consult = FakeConsultRepository()..writeStep = Duration.zero;
      final c = ProviderContainer(overrides: [consultRepositoryProvider.overrideWithValue(consult)]);
      addTearDown(c.dispose);
      final provider = caseQuestionsControllerProvider('c-0152');
      final partials = <String>[];
      c.listen(provider, (_, s) {
        if (s.partial != null) partials.add(s.partial!);
      });

      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(c.read(provider).loading, isFalse);
      await c.read(provider.notifier).ask('ما أقوى نقطة في موقفي؟');

      final s = c.read(provider);
      expect(partials, isNotEmpty);
      expect(partials.last.length, lessThan(s.messages.last.text.length));
      expect(s.partial, isNull);
      expect(s.waiting, isFalse);
      expect(s.messages.map((m) => m.fromDentist), [true, false]);
      expect(s.messages.last.citations, isNotEmpty);

      // Opened again later: the thread comes back from the repository.
      final again = ProviderContainer(overrides: [consultRepositoryProvider.overrideWithValue(consult)]);
      addTearDown(again.dispose);
      again.listen(provider, (_, _) {});
      await Future<void>.delayed(const Duration(milliseconds: 400));
      expect(again.read(provider).messages, hasLength(2));
    });

    test('a case question is its own line in the credit history', () {
      final line = CreditLine.fromJson({
        'id': 'l1',
        'type': 'usage',
        'created_at': '2026-12-09T10:00:00Z',
        'amount': -4.86,
        'balance_after': 931.52,
        'operation': 'case_ask',
      });
      expect(line.operation, CreditOperation.caseAsk);
      expect(line.title, 'سؤال عن قضية');
    });
  });

  test('the approved response exports as a PDF with the lawyer stamp', () async {
    final repo = FakeCasesRepository(currentProfile: () => null);
    final approved = await repo.getCase('c-0131');
    final draft = await repo.getDraft('c-0131');
    expect(draft.approvedBy, isNotNull);

    final bytes = await ApprovedPdf.build(approved, draft, now: DateTime(2026, 12, 9));

    expect(String.fromCharCodes(bytes.take(5)), '%PDF-');
    expect(bytes.length, greaterThan(10000), reason: 'the Arabic font is embedded');
    expect(ApprovedPdf.fileName(approved), 'DentLegal-${approved.code}.pdf');
  });
}

/// The fake repository, counting calls, with uploads that fail on demand like a dropped connection.
class _FlakyCases extends FakeCasesRepository {
  _FlakyCases() : super(currentProfile: () => null);

  Set<String> failUploadsOf = {};
  int created = 0;
  int analysesStarted = 0;
  final uploads = <String>[];

  @override
  Future<DentalCase> createCase(NewCaseInput input) {
    created++;
    return super.createCase(input);
  }

  @override
  Future<CaseDocument> uploadDocument(String caseId, CaseDocument doc) async {
    uploads.add(doc.id);
    if (failUploadsOf.contains(doc.id)) throw ApiError.network;
    return super.uploadDocument(caseId, doc);
  }

  @override
  Future<void> startAnalysis(String caseId) {
    analysesStarted++;
    return super.startAnalysis(caseId);
  }
}
