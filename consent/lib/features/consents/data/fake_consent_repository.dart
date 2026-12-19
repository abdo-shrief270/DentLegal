import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/fake/fake_latency.dart';

import '../../library/data/fake_library_data.dart';
import '../../patients/domain/patient.dart';
import '../domain/consent_models.dart';
import 'fake_composer.dart';

/// The clinic and doctor the fake records are made in (the selected clinic in fake mode).
typedef FakeConsentScope = ({
  String clinicId,
  String clinicNameAr,
  String? clinicNameEn,
  HeaderLogo? logo,
  String doctorId,
  String doctorName,
  String? licenceNo,
});

/// Fake mode (`MOCK_DATA`): consent records kept in memory for the run, composed locally by [FakeComposer] from the
/// fake library data, and served like docs/dental-consent-api.md §8 (numbering `DC-<year>-<6 digits>`, the GA record
/// with `-GA`, newest first, cursor pages, `Idempotency-Key` replay). A few synthetic drafts are there from the start.
class FakeConsentRepository implements ConsentRepository {
  FakeConsentRepository({
    required this.patient,
    required this.scope,
    this.latencyMs = 400,
    this.composer = const FakeComposer(),
    this.pageSize = 20,
    DateTime Function()? now,
    bool seed = true,
  }) : _now = now ?? DateTime.now {
    if (seed) _seed();
  }

  /// Looks a patient up (the fake patient repository), for the header.
  final Future<Patient> Function(String id) patient;
  final FakeConsentScope Function() scope;
  final int latencyMs;
  final FakeComposer composer;
  final int pageSize;
  final DateTime Function() _now;

  final List<FakeConsentRecord> _records = [];
  final Map<String, Consent> _byKey = {};
  int _sequence = 100;
  int _ids = 0;

  /// Every request that reached [create], for the tests.
  final List<NewConsent> created = [];

  Future<void> _delay() => latencyMs == 0 ? Future.value() : fakeLatency(latencyMs);

  @override
  Future<Consent> create(NewConsent consent, {required String idempotencyKey}) async {
    await _delay();
    if (_byKey[idempotencyKey] case final replay?) return replay;
    final Patient p;
    try {
      p = await patient(consent.patientId);
    } on ApiError catch (e) {
      if (e.status == 404) throw FakeComposer.validation('patient_id', 'not_found');
      rethrow;
    }
    created.add(consent);
    final record = _make(consent, p, _now().toUtc());
    _byKey[idempotencyKey] = record.consent;
    return record.consent;
  }

  @override
  Future<ConsentPage> list(ConsentQuery query, {String? cursor}) async {
    await _delay();
    final all = [
      for (final r in _records.reversed)
        if ((query.status == null || r.consent.summary.status == query.status) &&
            (query.patientId == null || r.consent.summary.patientId == query.patientId) &&
            (query.kind == null || r.consent.summary.kind == query.kind))
          r.consent.summary,
    ];
    final start = int.tryParse(cursor ?? '') ?? 0;
    final end = (start + pageSize).clamp(0, all.length);
    return ConsentPage(items: all.sublist(start.clamp(0, all.length), end), nextCursor: end < all.length ? '$end' : null);
  }

  @override
  Future<Consent> get(String id) async {
    await _delay();
    return _find(id).consent;
  }

  @override
  Future<ConsentDocument> preview(String id) async {
    await _delay();
    final r = _find(id);
    if (!r.consent.isDraft) throw const ApiError('consent_not_draft', 'لم يعد هذا الإقرار مسودة.', status: 409);
    // The `preview_opened` event the signing session needs for the current revision (contract §8, §11).
    r.previewedRevisions.add(r.consent.currentRevisionNo);
    return r.document;
  }

  /// A record and its document, for the fake signing session (contract §11) that changes its status.
  FakeConsentRecord record(String id) => _find(id);

  /// Sets a record's status, as the signing routes do on the server.
  void setStatus(String id, ConsentStatus status) {
    final r = _find(id);
    r.consent = r.consent.copyWith(
      summary: r.consent.summary.copyWith(status: status, updatedAt: _now().toUtc()),
    );
  }

  /// A new current revision, as a customisation from another device would make (for the stale-revision tests).
  void bumpRevision(String id) {
    final r = _find(id);
    final next = r.consent.currentRevisionNo + 1;
    r.consent = r.consent.copyWith(currentRevisionNo: next);
    r.document = r.document.copyWith(revisionNo: next);
  }

  FakeConsentRecord _find(String id) =>
      _records.where((r) => r.consent.id == id).firstOrNull ?? (throw const ApiError('not_found', 'العنصر المطلوب غير موجود.', status: 404));

  FakeConsentRecord _make(NewConsent input, Patient p, DateTime at) {
    final composed = composer.compose(input);
    final s = scope();
    final number = 'DC-${at.year}-${(++_sequence).toString().padLeft(6, '0')}';
    final id = 'cs-${++_ids}';
    final gaId = input.gaPlanned ? 'cs-${++_ids}' : null;
    final headerProcedures = [for (final cp in composed.procedures) HeaderProcedure(nameAr: cp.nameAr, nameEn: cp.nameEn, placeholders: cp.placeholders)];
    final general = input.kind == ConsentKind.general ? fakeTemplates.where((t) => t.$1 == input.generalTemplateId).firstOrNull : null;

    Consent consent(String id, String number, ConsentKind kind, FakeComposition c, {String? ga, String? parent}) => Consent(
      summary: ConsentSummary(
        id: id,
        number: number,
        kind: kind,
        patientId: p.id,
        patientName: p.fullName,
        proceduresCount: c.procedures.length,
        gaConsentId: ga,
        parentId: parent,
        createdAt: at,
        updatedAt: at,
      ),
      doctorId: s.doctorId,
      doctorName: s.doctorName,
      clinicId: s.clinicId,
      clinicNameAr: s.clinicNameAr,
      clinicNameEn: s.clinicNameEn,
      // The GA record has no procedures of its own and never carries the LA or radiography modules.
      procedures: c.procedures,
      localAnaesthesia: kind != ConsentKind.ga && input.localAnaesthesia,
      radiography: kind != ConsentKind.ga && input.radiography,
      gaPlanned: input.gaPlanned,
      isMinor: input.isMinor,
      languageLayout: input.languageLayout,
      identitySource: input.identitySource,
      usesDraftContent: c.usesDraft,
    );

    ConsentDocument document(Consent consent, FakeComposition c, (String, String) title) => ConsentDocument(
      consentId: consent.id,
      number: consent.summary.number,
      layout: input.languageLayout,
      watermark: c.usesDraft ? 'draft' : null,
      header: DocumentHeader(
        clinicNameAr: s.clinicNameAr,
        clinicNameEn: s.clinicNameEn,
        logo: s.logo,
        doctorName: s.doctorName,
        doctorLicenceNo: s.licenceNo,
        patientName: p.fullName,
        patientNationalIdLast4: p.nationalIdLast4,
        patientFileNo: p.fileNo,
        date: '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}',
        titleAr: title.$1,
        titleEn: title.$2,
        procedures: headerProcedures,
      ),
      blocks: c.blocks,
    );

    final main = consent(id, number, input.kind, composed, ga: gaId);
    final record = FakeConsentRecord(main, document(main, composed, general == null ? _treatmentTitle : (general.$6, general.$7)));
    _records.add(record);
    if (gaId != null) {
      final gaComposed = composer.composeGa(input);
      final ga = consent(gaId, '$number-GA', ConsentKind.ga, gaComposed, parent: id);
      _records.add(FakeConsentRecord(ga, document(ga, gaComposed, _gaTitle)));
    }
    return record;
  }

  static const _treatmentTitle = ('إقرار موافقة مستنيرة', 'Informed consent');
  static const _gaTitle = ('إقرار التخدير العام', 'General anaesthesia consent');

  /// Synthetic drafts for the demo, for patients of the fake patient repository.
  void _seed() {
    const seeds = <(Patient, NewConsent, String)>[
      (
        Patient(id: 'p-004', fullName: 'نورة سعد العتيبي', nationalIdLast4: '8123', fileNo: 'F11203'),
        NewConsent(
          patientId: 'p-004',
          procedures: [
            NewConsentProcedure(
              procedureId: 'pr-ENDO-RCT',
              placeholders: ProcedurePlaceholders(tooth: '36'),
            ),
          ],
          localAnaesthesia: true,
          radiography: true,
        ),
        '2026-12-14T08:20:00Z',
      ),
      (
        Patient(id: 'p-001', fullName: 'محمد عبدالله القحطاني', nationalIdLast4: '5678', fileNo: 'F10442'),
        NewConsent(
          patientId: 'p-001',
          procedures: [
            NewConsentProcedure(
              procedureId: 'pr-GEN-EXTRACTION',
              placeholders: ProcedurePlaceholders(tooth: '48'),
            ),
          ],
          localAnaesthesia: true,
          radiography: true,
          gaPlanned: true,
          languageLayout: LanguageLayout.sequential,
        ),
        '2026-12-16T10:05:00Z',
      ),
      (
        Patient(id: 'p-006', fullName: 'سارة خالد الغامدي', nationalIdLast4: '2345', fileNo: 'F11455'),
        NewConsent(
          patientId: 'p-006',
          procedures: [
            NewConsentProcedure(
              procedureId: 'pr-PERIO-DEEP-CLEANING',
              placeholders: ProcedurePlaceholders(area: 'الفك السفلي'),
            ),
          ],
          localAnaesthesia: true,
        ),
        '2026-12-17T12:40:00Z',
      ),
    ];
    for (final (p, input, at) in seeds) {
      _make(input, p, DateTime.parse(at));
    }
  }
}

/// One fake record: the record, its current document, and the revisions a preview was opened for.
class FakeConsentRecord {
  FakeConsentRecord(this.consent, this.document);

  Consent consent;
  ConsentDocument document;
  final Set<int> previewedRevisions = {};
}
