import 'dart:convert';
import 'dart:typed_data';

import 'package:crypto/crypto.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/fake/fake_latency.dart';

import '../../consents/data/fake_composer.dart';
import '../../consents/data/fake_consent_repository.dart';
import '../../consents/domain/consent_models.dart';
import '../../library/domain/library_models.dart';
import '../domain/lifecycle_models.dart';

/// Fake mode (`MOCK_DATA`): the §12 routes over the fake records, with the contract's rules and codes. The document of
/// a signed record is its snapshot; the files are the synthetic PDF and JSON export finalisation stored, served as
/// `data:` links; the verification hashes the stored bytes again. Withdrawal, addendum and corrected consent create
/// drafts that go through preview → present → sign → finalise like any record (`consent_not_signed`,
/// `withdrawal_exists`, `correction_exists`, `doctor_required`, `validation_failed`). The texts are synthetic
/// stand-ins for the `DEMO-WITHDRAWAL` and `DEMO-ADDENDUM` templates.
class FakeLifecycleRepository implements ConsentLifecycleRepository {
  FakeLifecycleRepository({required this.consents, this.latencyMs = 400, bool Function()? isDoctor}) : _isDoctor = isDoctor ?? (() => true);

  final FakeConsentRepository consents;
  final int latencyMs;
  final bool Function() _isDoctor;

  final Map<String, Consent> _byKey = {};

  /// Every call, for the tests.
  final List<String> calls = [];

  Future<void> _delay() => latencyMs == 0 ? Future.value() : fakeLatency(latencyMs);

  @override
  Future<ConsentDocument> document(String consentId) async {
    await _delay();
    calls.add('document');
    final r = consents.record(consentId);
    final signed = r.signed;
    if (signed == null) return r.document;
    return signed.snapshot.copyWith(
      signed: DocumentSigned(signedAt: signed.signedAt, verificationCode: signed.verificationCode, pdfSha256: signed.pdfSha256),
    );
  }

  @override
  Future<List<ConsentFileLink>> files(String consentId) async {
    await _delay();
    calls.add('files');
    final signed = consents.record(consentId).signed;
    if (signed == null) return const [];
    ConsentFileLink link(ConsentFileKind kind, Uint8List bytes, String mime) => ConsentFileLink(
      id: '$consentId-${kind.code}',
      kind: kind,
      size: bytes.length,
      sha256: sha256.convert(bytes).toString(),
      createdAt: signed.signedAt,
      url: 'data:$mime;base64,${base64Encode(bytes)}',
    );
    return [link(ConsentFileKind.finalPdf, signed.pdf, 'application/pdf'), link(ConsentFileKind.jsonExport, signed.json, 'application/json')];
  }

  @override
  Future<ConsentVerification> verification(String consentId) async {
    await _delay();
    calls.add('verification');
    final r = consents.record(consentId);
    final signed = r.signed;
    if (signed == null) throw _notSigned(r.consent.summary.status);
    final computed = sha256.convert(signed.pdf).toString();
    return ConsentVerification(
      number: r.consent.summary.number,
      signedAt: signed.signedAt,
      verificationCode: signed.verificationCode,
      storedSha256: signed.pdfSha256,
      computedSha256: computed,
      matches: computed == signed.pdfSha256,
      chainOk: !r.chainBroken,
    );
  }

  @override
  Future<Consent> withdrawal(String consentId, {String? reason}) async {
    await _delay();
    calls.add('withdrawal');
    final parent = _signedParent(consentId, const {ConsentKind.treatment, ConsentKind.general, ConsentKind.ga});
    final open = _openChild(consentId, (c) => c.summary.kind == ConsentKind.withdrawal);
    if (open != null) {
      throw ApiError('withdrawal_exists', 'يوجد سحب موافقة مفتوح لهذا الإقرار.', status: 409, details: {'consent_id': open.id});
    }
    final r = reason?.trim() ?? '';
    if (r.length > maxWithdrawalReason) throw FakeComposer.validation('reason', 'max');
    final record = consents.addFollowUp(
      parent,
      kind: ConsentKind.withdrawal,
      title: ('إقرار سحب الموافقة', 'Withdrawal of consent'),
      blocks: [
        ..._template('w', [
          (
            'أقرّ أنا الموقّع أدناه بسحب موافقتي على الإقرار المشار إليه أعلاه، وأن الطبيب شرح لي ما قد يترتب على عدم إكمال العلاج.',
            'I, the undersigned, withdraw my consent given in the consent named above. The doctor explained what may follow if the treatment is not completed.',
          ),
          (
            'أعلم أن سحب الموافقة لا يُلغي ما تم من إجراءات قبل تاريخه.',
            'I understand that withdrawing my consent does not undo anything done before this date.',
          ),
        ]),
        if (r.isNotEmpty) _addition(ar: 'سبب السحب: $r', en: '', policy: EditPolicy.additionOnly),
      ],
    );
    return consents.withChildren(record.consent);
  }

  @override
  Future<Consent> addendum(String consentId, AddendumInput input) async {
    await _delay();
    calls.add('addendum');
    final parent = _signedParent(consentId, const {ConsentKind.treatment, ConsentKind.general, ConsentKind.ga});
    final codes = <String, List<String>>{
      if (input.textAr.trim().isEmpty) 'text_ar': ['required'] else if (input.textAr.trim().length > AddendumInput.maxText) 'text_ar': ['max'],
      if ((input.textEn?.trim().length ?? 0) > AddendumInput.maxText) 'text_en': ['max'],
      if (input.reason.trim().isEmpty) 'reason': ['required'] else if (input.reason.trim().length > AddendumInput.maxReason) 'reason': ['max'],
    };
    if (codes.isNotEmpty) throw _validation(codes);
    final record = consents.addFollowUp(
      parent,
      kind: ConsentKind.addendum,
      title: ('ملحق إقرار موافقة', 'Consent addendum'),
      blocks: [
        ..._template('a', [
          (
            'هذا ملحق بالإقرار المشار إليه أعلاه، ويُقرأ معه. يبقى ما ورد في الإقرار الأصلي سارياً ما لم يُعدّله هذا الملحق.',
            'This is an addendum to the consent named above and is read with it. The original consent stays in force except where this addendum changes it.',
          ),
        ]),
        _addition(ar: input.textAr.trim(), en: input.textEn?.trim() ?? '', policy: EditPolicy.additionOnly),
      ],
    );
    return consents.withChildren(record.consent);
  }

  @override
  Future<Consent> correction(String consentId, NewConsent consent, {required String idempotencyKey}) async {
    await _delay();
    calls.add('correction');
    if (_byKey[idempotencyKey] case final replay?) return replay;
    if (!_isDoctor()) throw const ApiError('doctor_required', 'هذا الإجراء للطبيب فقط.', status: 403);
    final parent = _signedParent(consentId, const {ConsentKind.treatment, ConsentKind.general});
    if (_openCorrection(consentId) case final open?) {
      throw ApiError('correction_exists', 'يوجد إقرار مُصحّح مفتوح لهذا الإقرار.', status: 409, details: {'consent_id': open.id});
    }
    final record = await consents.composeRecord(consent.copyWith(patientId: parent.consent.summary.patientId));
    consents.update(record.consent.id, (c) => c.copyWith(supersedesId: consentId));
    final result = consents.withChildren(consents.record(record.consent.id).consent);
    _byKey[idempotencyKey] = result;
    return result;
  }

  @override
  Future<Uint8List> download(ConsentFileLink file) async {
    await _delay();
    calls.add('download:${file.kind.code}');
    if (!file.url.startsWith('data:')) throw ApiError.network;
    return UriData.parse(file.url).contentAsBytes();
  }

  FakeConsentRecord _signedParent(String id, Set<ConsentKind> kinds) {
    final r = consents.record(id);
    // As the server: the kind first (409 `parent_kind_not_allowed`), then the status (409 `consent_not_signed`).
    if (!kinds.contains(r.consent.summary.kind)) {
      throw ApiError(
        'parent_kind_not_allowed',
        'لا ينطبق هذا الإجراء على هذا النوع من الإقرارات.',
        status: 409,
        details: {'kind': r.consent.summary.kind.name},
      );
    }
    if (r.consent.summary.status != ConsentStatus.signed) throw _notSigned(r.consent.summary.status);
    return r;
  }

  /// A follow-up of [parentId] still on its way (neither signed nor declined).
  Consent? _openChild(String parentId, bool Function(Consent c) test) => consents.records
      .map((r) => r.consent)
      .where((c) => c.summary.parentId == parentId && test(c) && c.summary.status != ConsentStatus.signed && c.summary.status != ConsentStatus.declined)
      .firstOrNull;

  Consent? _openCorrection(String parentId) => consents.records
      .map((r) => r.consent)
      .where((c) => c.supersedesId == parentId && c.summary.status != ConsentStatus.signed && c.summary.status != ConsentStatus.declined)
      .firstOrNull;

  static List<ConsentBlock> _template(String code, List<(String, String)> bodies) => [
    for (final (i, (ar, en)) in bodies.indexed)
      ConsentBlock(
        key: 'g.s${i + 1}',
        group: BlockGroup.general,
        sectionType: 'general',
        bodyAr: ar,
        bodyEn: en,
        mandatory: true,
        source: BlockSource(templateId: 'tpl-demo-$code', versionId: 'tv-demo-$code', sectionId: 'sec-demo-$code-${i + 1}'),
      ),
    ConsentBlock(
      key: 'g.s${bodies.length + 1}',
      group: BlockGroup.general,
      sectionType: 'patient_ack',
      bodyAr: 'قرأتُ هذا النص وفهمته، وأُقرّ بما ورد فيه.',
      bodyEn: 'I have read and understood this text and I acknowledge it.',
      mandatory: true,
      source: BlockSource(templateId: 'tpl-demo-$code', versionId: 'tv-demo-$code', sectionId: 'sec-demo-$code-ack'),
    ),
  ];

  static ConsentBlock _addition({required String ar, required String en, required EditPolicy policy}) =>
      ConsentBlock(key: 'x1', group: BlockGroup.additions, sectionType: 'additions', editPolicy: policy, bodyAr: ar, bodyEn: en);

  static ApiError _notSigned(ConsentStatus status) =>
      ApiError('consent_not_signed', 'هذا الإجراء لإقرار موقّع فقط.', status: 409, details: {'status': status.code});

  static ApiError _validation(Map<String, List<String>> codes) => ApiError(
    'validation_failed',
    'تحقق من البيانات المدخلة.',
    status: 422,
    details: {
      'fields': {
        for (final f in codes.keys) f: ['قيمة غير مقبولة.'],
      },
      'codes': codes,
    },
  );
}
