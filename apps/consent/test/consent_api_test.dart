import 'package:dental_consent/features/consents/data/http_consent_repository.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/consents/presentation/consent_errors.dart';
import 'package:dental_consent/features/library/domain/library_models.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/l10n/app_localizations.dart';
import 'package:dio/dio.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_adapter.dart';

/// The consent HTTP repository against the JSON of docs/dental-consent-api.md §8, and the error mapping. Synthetic data.
void main() {
  late FakeAdapter adapter;

  HttpConsentRepository repo(Map<String, Object Function(RequestOptions r)> routes) {
    adapter = FakeAdapter(routes);
    final api = ApiClient(tokens: MemoryTokenStore(), baseUrl: 'http://api.test');
    api.dio.httpClientAdapter = adapter;
    return HttpConsentRepository(api);
  }

  const id = '0193f6a2-7c1e-7000-8000-00000000c001';
  const gaId = '0193f6a2-7c1e-7000-8000-00000000c002';

  Map<String, Object?> summaryJson({String status = 'draft', String? ga = gaId}) => {
    'id': id,
    'number': 'DC-2026-000123',
    'kind': 'treatment',
    'status': status,
    'patient': {'id': 'p-1', 'full_name': 'سارة خالد التجريبية'},
    'procedures_count': 2,
    'ga_consent_id': ga,
    'parent_id': null,
    'created_at': '2026-12-19T08:30:00Z',
    'updated_at': '2026-12-19T08:31:00Z',
  };

  Map<String, Object?> consentJson() => {
    ...summaryJson(),
    'doctor': {'id': 'd-1', 'name': 'د. أحمد التجريبي'},
    'clinic': {'id': 'cl-1', 'name_ar': 'عيادة تجريبية', 'name_en': 'Demo Clinic'},
    'procedures': [
      {
        'procedure_id': 'pr-1',
        'code': 'ENDO-RCT',
        'name_ar': 'علاج قناة الجذر',
        'name_en': 'Root canal treatment',
        'template_id': 't-1',
        'template_version_id': 'tv-1',
        'version_no': 2,
        'is_draft': false,
        'placeholders': {'tooth': '36'},
      },
    ],
    'local_anaesthesia': true,
    'radiography': false,
    'ga_planned': true,
    'is_minor': false,
    'language_layout': 'sequential',
    'identity_source': 'ocr',
    'current_revision_no': 1,
    'uses_draft_content': true,
    'signed_at': null,
  };

  test('create posts the body with the Idempotency-Key and maps the record', () async {
    final r = repo({
      'POST /dc/consents': (_) => FakeAdapter.status(201, {'data': consentJson()}),
    });
    final created = await r.create(
      const NewConsent(
        patientId: 'p-1',
        procedures: [
          NewConsentProcedure(
            procedureId: 'pr-1',
            placeholders: ProcedurePlaceholders(tooth: '36'),
          ),
        ],
        gaPlanned: true,
      ),
      idempotencyKey: 'key-1',
    );
    expect(adapter.sent.single.headers['Idempotency-Key'], 'key-1');
    expect((adapter.bodies('POST', '/dc/consents').single as Map)['procedures'], [
      {
        'procedure_id': 'pr-1',
        'placeholders': {'tooth': '36', 'area': null},
      },
    ]);
    expect(created.summary.gaConsentId, gaId);
    expect(created.summary.hasGaLink, isTrue);
    expect(created.doctorName, 'د. أحمد التجريبي');
    expect(created.clinicNameEn, 'Demo Clinic');
    expect(created.procedures.single.placeholders, const ProcedurePlaceholders(tooth: '36'));
    expect(created.procedures.single.versionNo, 2);
    expect(created.languageLayout, LanguageLayout.sequential);
    expect(created.identitySource, 'ocr');
    expect(created.usesDraftContent, isTrue);
    expect(created.isDraft, isTrue);
  });

  test('list sends the filters and the cursor, and reads the cursor meta', () async {
    final r = repo({
      'GET /dc/consents': (req) => {
        'data': [summaryJson(), summaryJson(status: 'signed', ga: null)],
        'meta': {
          'path': 'http://api.test/api/v1/dc/consents',
          'per_page': 20,
          'next_cursor': req.uri.queryParameters['cursor'] == null ? 'eyJjIjoxfQ' : null,
          'prev_cursor': null,
        },
      },
    });
    final first = await r.list(const ConsentQuery(statuses: [ConsentStatus.draft], patientId: 'p-1'));
    expect(adapter.sent.last.uri.queryParameters, {'status': 'draft', 'patient_id': 'p-1'});
    expect(first.nextCursor, 'eyJjIjoxfQ');
    expect(first.items.first.patientName, 'سارة خالد التجريبية');
    expect(first.items.first.createdAt, DateTime.utc(2026, 12, 19, 8, 30));
    expect(first.items.last.status, ConsentStatus.signed);
    expect(first.items.last.hasGaLink, isFalse);

    final second = await r.list(const ConsentQuery(kinds: [ConsentKind.ga]), cursor: 'eyJjIjoxfQ');
    expect(adapter.sent.last.uri.queryParameters, {'kind': 'ga', 'cursor': 'eyJjIjoxfQ'});
    expect(second.nextCursor, isNull);
  });

  test('preview maps the document: header, logo in mm, blocks with policy, condition and source', () async {
    final r = repo({
      'POST /dc/consents/$id/preview': (_) => {
        'data': {
          'consent_id': id,
          'number': 'DC-2026-000123',
          'revision_no': 1,
          'layout': 'side_by_side',
          'watermark': 'draft',
          'header': {
            'clinic': {
              'name_ar': 'عيادة تجريبية',
              'name_en': 'Demo Clinic',
              'logo': {'url': 'https://files.test/logo.png', 'height_mm': 22},
            },
            'doctor': {'name': 'د. أحمد التجريبي', 'licence_no': '12-RD-0001'},
            'patient': {
              'full_name': 'سارة',
              'national_id': '1000000017',
              'medical_file_no': 'F20931',
              'mobile_masked': '05• ••• 0123',
              'mobile_owner': 'guardian',
              'age': 9,
            },
            'date': '2026-12-19',
            'title_ar': 'إقرار موافقة مستنيرة',
            'title_en': 'Informed consent',
            'procedures': [
              {
                'name_ar': 'علاج قناة الجذر',
                'name_en': 'Root canal treatment',
                'placeholders': {'tooth': '36'},
              },
            ],
          },
          'blocks': [
            {
              'key': 'p1.s3',
              'group': 'procedure',
              'procedure_index': 1,
              'section_type': 'risks',
              'condition': 'always',
              'dedupe_key': null,
              'edit_policy': 'deletion_restricted',
              'mandatory': true,
              'review_on_change': true,
              'body_ar': 'نص',
              'body_en': 'Text',
              'source': {'template_id': 't-1', 'version_id': 'tv-1', 'section_id': 's-3'},
            },
            {
              'key': 'm.la.s1',
              'group': 'module',
              'procedure_index': null,
              'section_type': 'local_anaesthesia',
              'condition': 'local_anaesthesia',
              'dedupe_key': 'module.la.general',
              'edit_policy': 'locked',
              'mandatory': true,
              'review_on_change': true,
              'body_ar': 'ت',
              'body_en': 'LA',
              'source': {'template_id': 't-la', 'version_id': 'tv-la', 'section_id': 's-la'},
            },
          ],
        },
      },
    });
    final d = await r.preview(id);
    expect(adapter.sent.single.method, 'POST');
    expect(d.isDraft, isTrue);
    expect(d.layout, LanguageLayout.sideBySide);
    expect(d.header.logo, const HeaderLogo(url: 'https://files.test/logo.png', heightMm: 22));
    expect(d.header.doctorLicenceNo, '12-RD-0001');
    // §9.5: the national ID in full, the mobile masked, with whose number it is and the age.
    expect(d.header.patientNationalId, '1000000017');
    expect(d.header.patientMobileMasked, '05• ••• 0123');
    expect(d.header.patientMobileOwner, MobileOwner.guardian);
    expect(d.header.patientAge, 9);
    expect(d.header.procedures.single.placeholders.tooth, '36');
    expect(d.blocks.first.editPolicy, EditPolicy.deletionRestricted);
    expect(d.blocks.first.procedureIndex, 1);
    expect(d.blocks.first.source.sectionId, 's-3');
    expect(d.blocks.last.group, BlockGroup.module);
    expect(d.blocks.last.module, 'la');
    expect(d.blocks.last.condition, SectionCondition.localAnaesthesia);
  });

  test('get maps the record; a 409 consent_not_draft on preview stays an ApiError', () async {
    final r = repo({
      'GET /dc/consents/$id': (_) => {'data': consentJson()},
      'POST /dc/consents/$id/preview': (_) => FakeAdapter.status(409, {
        'error': {'code': 'consent_not_draft', 'message': 'رسالة', 'details': {}},
      }),
    });
    expect((await r.get(id)).summary.number, 'DC-2026-000123');
    await expectLater(r.preview(id), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'consent_not_draft')));
  });

  group('error mapping', () {
    final ar = lookupAppLocalizations(const Locale('ar'));
    final en = lookupAppLocalizations(const Locale('en'));
    ApiError e(String code, int status, [Map<String, dynamic> details = const {}]) => ApiError(code, 'رسالة', status: status, details: details);

    test('kinds', () {
      expect(consentErrorKind(e('template_not_published', 422)), ConsentErrorKind.templateNotPublished);
      expect(consentErrorKind(e('entitlement_required', 403)), ConsentErrorKind.entitlement);
      expect(consentErrorKind(e('grant_required', 403)), ConsentErrorKind.grant);
      expect(consentErrorKind(e('clinic_membership_required', 403)), ConsentErrorKind.forbidden);
      expect(consentErrorKind(e('validation_failed', 422)), ConsentErrorKind.validation);
      expect(consentErrorKind(e('ocr_job_invalid', 422)), ConsentErrorKind.ocrJob);
      expect(consentErrorKind(e('consent_not_draft', 409)), ConsentErrorKind.notDraft);
      expect(consentErrorKind(e('not_found', 404)), ConsentErrorKind.notFound);
      expect(consentErrorKind(ApiError.network), ConsentErrorKind.offline);
      expect(consentErrorKind(StateError('x')), ConsentErrorKind.unexpected);
    });

    test('localised messages, naming the procedure', () {
      final unpublished = e('template_not_published', 422, {'procedure_id': 'pr-1'});
      expect(unpublishedProcedureId(unpublished), 'pr-1');
      expect(consentErrorMessage(ar, unpublished, procedureName: 'علاج قناة الجذر'), contains('«علاج قناة الجذر»'));
      expect(consentErrorMessage(en, unpublished, procedureName: 'Root canal treatment'), contains('Root canal treatment'));
      expect(consentErrorMessage(en, e('template_not_published', 422, {'template_kind': 'ga'})), en.consentErrorGaTemplateMissing);
      expect(consentErrorMessage(en, e('template_not_published', 422, {'template_code': 'MOD-LA-GENERAL'})), en.consentErrorModuleNotPublished);
      expect(consentErrorMessage(ar, e('entitlement_required', 403)), ar.consentErrorEntitlement);
      expect(consentErrorMessage(en, e('grant_required', 403)), en.consentErrorGrant);
      expect(consentErrorMessage(en, e('ocr_job_invalid', 422)), en.consentErrorOcrJob);
    });

    test('validation codes from error.details.codes', () {
      final notSelectable = e('validation_failed', 422, {
        'codes': {
          'procedures.1.procedure_id': ['procedure_not_selectable'],
        },
      });
      expect(notSelectableProcedureIndex(notSelectable), 1);
      expect(consentErrorMessage(en, notSelectable, procedureName: 'Crown'), contains('Crown'));
      expect(
        consentErrorMessage(
          en,
          e('validation_failed', 422, {
            'codes': {
              'patient_id': ['not_found'],
            },
          }),
        ),
        en.consentErrorPatientNotFound,
      );
      expect(
        consentErrorMessage(
          ar,
          e('validation_failed', 422, {
            'codes': {
              'general_template_id': ['template_not_selectable'],
            },
          }),
        ),
        ar.consentErrorGeneralNotSelectable,
      );
      expect(consentErrorMessage(en, e('validation_failed', 422)), en.consentErrorValidation);
    });
  });
}
