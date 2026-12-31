import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/consents/data/http_consent_repository.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/consents/presentation/consent_providers.dart';
import 'package:dental_consent/features/library/data/fake_library_repository.dart';
import 'package:dental_consent/features/library/domain/library_models.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/wizard/domain/wizard_state.dart';
import 'package:dental_consent/features/wizard/presentation/wizard_controller.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_adapter.dart';
import 'support/feature_harness.dart';

/// The wizard's state: step validation, the LA/radiography pre-tick, ordering, and the exact `POST /dc/consents` body.
void main() {
  const patient = Patient(id: 'p-004', fullName: 'نورة سعد العتيبي', nationalIdLast4: '8123', fileNo: 'F11203');
  late Procedure rct;
  late Procedure extraction;
  late Procedure scaling;

  setUpAll(() async {
    const library = FakeLibraryRepository(latencyMs: 0);
    final endo = await library.procedures('sp-endodontics');
    final general = await library.procedures('sp-general');
    rct = endo.firstWhere((p) => p.id == 'pr-ENDO-RCT');
    extraction = general.firstWhere((p) => p.id == 'pr-GEN-EXTRACTION');
    scaling = general.firstWhere((p) => p.id == 'pr-GEN-SCALING');
  });

  (ProviderContainer, NewConsentWizard) make({ConsentRepository? repo}) {
    final c = ProviderContainer(overrides: [if (repo != null) consentRepositoryProvider.overrideWithValue(repo)]);
    addTearDown(c.dispose);
    c.listen(newConsentWizardProvider, (_, _) {});
    return (c, c.read(newConsentWizardProvider.notifier));
  }

  test('each step is checked before the next opens; problems show only once the user tried', () {
    final (c, w) = make();
    WizardState s() => c.read(newConsentWizardProvider);
    expect(s().step, WizardStep.patient);
    expect(w.next(), isFalse);
    expect(s().attempted, {WizardStep.patient});
    expect(s().issues(WizardStep.patient), [WizardIssue.noPatient]);

    w.selectPatient(patient);
    expect(w.next(), isTrue);
    expect(s().step, WizardStep.type);
    expect(w.next(), isTrue);
    expect(s().step, WizardStep.procedures);
    expect(w.next(), isFalse);
    expect(s().issues(WizardStep.procedures), [WizardIssue.noProcedures]);
    expect(w.goTo(WizardStep.review), isFalse, reason: 'steps after an invalid one stay closed');

    w.toggleProcedure(rct);
    w.setTooth(rct.id, '3');
    expect(s().issues(WizardStep.procedures), [WizardIssue.invalidTooth]);
    w.setTooth(rct.id, '٣٦');
    expect(s().isValid(WizardStep.procedures), isTrue);
    expect(w.next(), isTrue);
    expect(w.next(), isTrue);
    expect(w.next(), isTrue);
    expect(s().step, WizardStep.review);
    expect(s().complete, isTrue);
  });

  test('answers survive going back and forth', () {
    final (c, w) = make();
    w
      ..selectPatient(patient)
      ..next()
      ..next()
      ..toggleProcedure(rct)
      ..setArea(rct.id, 'الفك السفلي')
      ..next()
      ..setGaPlanned(true)
      ..back()
      ..back()
      ..back();
    final s = c.read(newConsentWizardProvider);
    expect(s.step, WizardStep.patient);
    expect(s.patient, patient);
    expect(s.procedures.single.area, 'الفك السفلي');
    expect(s.gaPlanned, isTrue);
    expect(w.back(), isFalse, reason: 'the first step closes the wizard');
  });

  test('a general consent skips the procedures step and needs a general form', () {
    final (c, w) = make();
    w
      ..selectPatient(patient)
      ..next()
      ..setKind(ConsentKind.general);
    final s = c.read(newConsentWizardProvider);
    expect(s.steps, isNot(contains(WizardStep.procedures)));
    expect(w.next(), isFalse);
    expect(c.read(newConsentWizardProvider).issues(WizardStep.type), [WizardIssue.noGeneralTemplate]);
    w.setGeneralTemplate(const TemplateSummary(id: 'tp-GEN-FORM', code: 'GEN-FORM', kind: 'general', titleAr: 'عام', titleEn: 'General'));
    expect(w.next(), isTrue);
    expect(c.read(newConsentWizardProvider).step, WizardStep.questions);
  });

  test('LA and radiography start ticked when any chosen procedure has them by default, until the doctor decides', () {
    final (c, w) = make();
    WizardState s() => c.read(newConsentWizardProvider);
    w.toggleProcedure(scaling);
    expect((s().localAnaesthesia, s().radiography), (false, false));
    w.toggleProcedure(extraction);
    expect((s().localAnaesthesia, s().radiography), (true, true));
    expect(s().localAnaesthesiaSuggested, isTrue);

    w.setRadiography(false);
    w.toggleProcedure(rct);
    expect((s().localAnaesthesia, s().radiography), (true, false), reason: 'the doctor\'s answer stands');
    w
      ..removeProcedure(extraction.id)
      ..removeProcedure(rct.id);
    expect(s().localAnaesthesia, isFalse, reason: 'untouched: follows the procedures');
    expect(s().radiography, isFalse);
  });

  test('at most ten procedures', () {
    final (c, w) = make();
    for (var i = 0; i < 10; i++) {
      expect(w.toggleProcedure(rct.copyWith(id: 'pr-$i')), isTrue);
    }
    expect(w.toggleProcedure(rct), isFalse);
    expect(c.read(newConsentWizardProvider).procedures, hasLength(10));
  });

  test('FDI tooth numbers: two digits, permanent and primary, several at once, Arabic-Indic accepted', () {
    expect(ToothNumbers.normalise('36'), '36');
    expect(ToothNumbers.normalise('١١، ٢١'), '11, 21');
    expect(ToothNumbers.normalise('55 85'), '55, 85');
    for (final bad in ['3', '19', '56', '90', '361', 'ab']) {
      expect(ToothNumbers.normalise(bad), isNull, reason: bad);
    }
  });

  test('the POST body matches the contract exactly, procedures in the order set', () {
    final (c, w) = make();
    w
      ..selectPatient(patient)
      ..toggleProcedure(extraction)
      ..toggleProcedure(rct)
      ..setTooth(rct.id, '36')
      ..setArea(extraction.id, ' الفك السفلي ')
      ..moveProcedure(1, 0)
      ..setRadiography(false)
      ..setGaPlanned(true)
      ..setLayout(LanguageLayout.sequential);
    expect(c.read(newConsentWizardProvider).toRequest().toJson(), {
      'patient_id': 'p-004',
      'kind': 'treatment',
      'general_template_id': null,
      'procedures': [
        {
          'procedure_id': 'pr-ENDO-RCT',
          'placeholders': {'tooth': '36', 'area': null},
        },
        {
          'procedure_id': 'pr-GEN-EXTRACTION',
          'placeholders': {'tooth': null, 'area': 'الفك السفلي'},
        },
      ],
      'local_anaesthesia': true,
      'radiography': false,
      'ga_planned': true,
      'is_minor': false,
      'language_layout': 'sequential',
      'identity_source': 'manual',
      'ocr_job_id': null,
    });
  });

  test('a general consent sends its template, no procedures, and never ga_planned; OCR sends its job', () {
    final (c, w) = make();
    w
      ..selectPatient(patient, identitySource: 'ocr', ocrJobId: 'ocr-1')
      ..setGaPlanned(true)
      ..setKind(ConsentKind.general)
      ..setGeneralTemplate(const TemplateSummary(id: 'tp-G', code: 'G', kind: 'general', titleAr: 'ع', titleEn: 'G'))
      ..setMinor(true);
    final body = c.read(newConsentWizardProvider).toRequest().toJson();
    expect(body['kind'], 'general');
    expect(body['general_template_id'], 'tp-G');
    expect(body['procedures'], isEmpty);
    expect(body['ga_planned'], isFalse);
    expect(body['is_minor'], isTrue);
    expect(body['identity_source'], 'ocr');
    expect(body['ocr_job_id'], 'ocr-1');
  });

  test('id_document_checked: sent only when ticked in the patient step; cleared with the patient', () {
    final (c, w) = make();
    w.selectPatient(patient, idDocumentChecked: true);
    expect(c.read(newConsentWizardProvider).toRequest().toJson()['id_document_checked'], isTrue);
    w.setIdDocumentChecked(false);
    expect(c.read(newConsentWizardProvider).toRequest().toJson().containsKey('id_document_checked'), isFalse);
    w
      ..setIdDocumentChecked(true)
      ..clearPatient()
      ..selectPatient(patient);
    expect(c.read(newConsentWizardProvider).idDocumentChecked, isFalse);
  });

  test('moving a procedure is reflected in what is sent, with an Idempotency-Key that changes with the content', () async {
    final adapter = FakeAdapter({
      'POST /dc/consents': (r) => FakeAdapter.status(201, {
        'data': {
          'id': 'c-1',
          'number': 'DC-2026-000001',
          'status': 'draft',
          'kind': 'treatment',
          'patient': {'id': 'p-004', 'full_name': 'x'},
        },
      }),
    });
    final api = ApiClient(tokens: MemoryTokenStore(), baseUrl: 'http://api.test');
    api.dio.httpClientAdapter = adapter;
    final (c, w) = make(repo: HttpConsentRepository(api));
    w
      ..selectPatient(patient)
      ..toggleProcedure(rct)
      ..toggleProcedure(extraction)
      ..toggleProcedure(scaling)
      ..moveProcedure(2, 0);
    final key = c.read(newConsentWizardProvider).idempotencyKey;
    expect(key, matches(RegExp(r'^[0-9a-f]{8}-[0-9a-f]{4}-4[0-9a-f]{3}-[89ab][0-9a-f]{3}-[0-9a-f]{12}$')));

    final created = await w.submit();
    expect(created?.id, 'c-1');
    final sent = adapter.bodies('POST', '/dc/consents').single as Map;
    expect([for (final p in sent['procedures'] as List) (p as Map)['procedure_id']], ['pr-GEN-SCALING', 'pr-ENDO-RCT', 'pr-GEN-EXTRACTION']);
    expect(adapter.sent.single.headers['Idempotency-Key'], key);

    w.moveProcedure(0, 2);
    expect(c.read(newConsentWizardProvider).idempotencyKey, isNot(key));
  });

  test('a failed create keeps the answers and the error; template_not_published leads back to its procedure', () async {
    final repo = FakeConsentRepository(patient: (_) async => patient, scope: testConsentScope, latencyMs: 0, seed: false);
    final (c, w) = make(repo: repo);
    final composite = scaling.copyWith(id: 'pr-GEN-COMPOSITE');
    w
      ..selectPatient(patient)
      ..next()
      ..next()
      ..toggleProcedure(rct)
      ..toggleProcedure(composite);
    for (var i = 0; i < 4; i++) {
      w.next();
    }
    expect(c.read(newConsentWizardProvider).step, WizardStep.review);
    expect(await w.submit(), isNull);
    final s = c.read(newConsentWizardProvider);
    expect(s.error, isA<ApiError>().having((e) => e.details['procedure_id'], 'procedure', 'pr-GEN-COMPOSITE'));
    expect(s.procedures, hasLength(2));
    w.showUnpublishedProcedure();
    expect(c.read(newConsentWizardProvider).step, WizardStep.procedures);
    w.removeProcedure(composite.id);
    expect(c.read(newConsentWizardProvider).error, isNull);
    expect((await w.submit())?.summary.number, startsWith('DC-'));
  });

  test('department («القسم / الوحدة»): optional, trimmed, for a treatment or a general consent; kept by a correction', () {
    final (c, w) = make();
    w
      ..selectPatient(patient)
      ..toggleProcedure(rct);
    expect(c.read(newConsentWizardProvider).toRequest().toJson().containsKey('department'), isFalse, reason: 'not given: not sent');
    w.setDepartment('   ');
    expect(c.read(newConsentWizardProvider).toRequest().toJson().containsKey('department'), isFalse, reason: 'blank: not sent');
    w.setDepartment('  قسم   التقويم ');
    expect(c.read(newConsentWizardProvider).toRequest().toJson()['department'], 'قسم التقويم');
    expect(c.read(newConsentWizardProvider).isValid(WizardStep.review), isTrue, reason: 'never blocks');

    w
      ..setKind(ConsentKind.general)
      ..setGeneralTemplate(const TemplateSummary(id: 'tp-G', code: 'G', kind: 'general', titleAr: 'ع', titleEn: 'G'));
    expect(c.read(newConsentWizardProvider).toRequest().toJson()['department'], 'قسم التقويم', reason: 'a general consent has no procedures step');

    final consent = Consent.fromJson({
      'id': 'cs-9',
      'number': 'DC-2026-000009',
      'kind': 'general',
      'status': 'signed',
      'patient': {'id': 'p-004', 'full_name': 'x'},
      'department': 'Dept. 3',
    });
    expect(consent.department, 'Dept. 3');
    w.startCorrection(consent, patient);
    expect(c.read(newConsentWizardProvider).department, 'Dept. 3');
  });

  test('the fake repository puts the department and the patient\'s sex into the document header, as the server', () async {
    final repo = FakeConsentRepository(
      patient: (_) async => patient.copyWith(sex: PatientSex.female),
      scope: testConsentScope,
      latencyMs: 0,
      seed: false,
    );
    final created = await repo.create(
      const NewConsent(
        patientId: 'p-004',
        procedures: [NewConsentProcedure(procedureId: 'pr-ENDO-RCT')],
        department: ' قسم التقويم ',
      ),
      idempotencyKey: 'k-dept',
    );
    expect(created.department, 'قسم التقويم');
    final header = (await repo.preview(created.id)).header;
    expect(header.department, 'قسم التقويم');
    expect(header.patientSex, PatientSex.female);
  });

  test('the fake repository replays a repeated Idempotency-Key with the original record', () async {
    final repo = FakeConsentRepository(patient: (_) async => patient, scope: testConsentScope, latencyMs: 0, seed: false);
    const body = NewConsent(
      patientId: 'p-004',
      procedures: [NewConsentProcedure(procedureId: 'pr-ENDO-RCT')],
    );
    final first = await repo.create(body, idempotencyKey: 'k-1');
    final again = await repo.create(body, idempotencyKey: 'k-1');
    expect(again, first);
    expect((await repo.list(const ConsentQuery())).items, hasLength(1));
  });

  test('the fake repository: an unknown patient is a 422 with patient_id: not_found', () async {
    final repo = FakeConsentRepository(
      patient: (_) async => throw const ApiError('not_found', 'x', status: 404),
      scope: testConsentScope,
      latencyMs: 0,
      seed: false,
    );
    await expectLater(
      repo.create(
        const NewConsent(
          patientId: 'p-x',
          procedures: [NewConsentProcedure(procedureId: 'pr-ENDO-RCT')],
        ),
        idempotencyKey: 'k',
      ),
      throwsA(
        isA<ApiError>().having((e) => e.details['codes'], 'codes', {
          'patient_id': ['not_found'],
        }),
      ),
    );
  });

  test('the GA record: linked both ways, no procedures or modules of its own, the parent\'s procedures in its header', () async {
    final repo = FakeConsentRepository(patient: (_) async => patient, scope: testConsentScope, latencyMs: 0, seed: false);
    final created = await repo.create(
      const NewConsent(
        patientId: 'p-004',
        procedures: [
          NewConsentProcedure(
            procedureId: 'pr-ENDO-RCT',
            placeholders: ProcedurePlaceholders(tooth: '36'),
          ),
        ],
        localAnaesthesia: true,
        gaPlanned: true,
      ),
      idempotencyKey: 'k',
    );
    final gaId = created.summary.gaConsentId!;
    final ga = await repo.get(gaId);
    expect(ga.summary.kind, ConsentKind.ga);
    expect(ga.summary.parentId, created.id);
    expect(ga.summary.number, '${created.summary.number}-GA');
    expect((ga.localAnaesthesia, ga.radiography), (false, false));
    expect(ga.procedures, isEmpty);
    final doc = await repo.preview(gaId);
    expect(doc.header.procedures.single.nameEn, 'Root canal treatment');
    expect(doc.blocks.where((b) => b.group == BlockGroup.module), isEmpty);
    expect(doc.header.titleEn, 'General anaesthesia consent');
  });
}
