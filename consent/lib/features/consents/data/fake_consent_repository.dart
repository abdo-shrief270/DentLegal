import 'dart:typed_data';

import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/fake/fake_latency.dart';

import '../../customize/domain/change_rules.dart';
import '../../customize/domain/customization_models.dart';
import '../../library/data/fake_library_data.dart';
import '../../library/data/fake_template_fields.dart';
import '../../library/domain/library_models.dart';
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
/// with `-GA`, newest first, cursor pages, `Idempotency-Key` replay). A few synthetic drafts are there from the start;
/// with `history`, older records in every status too. The records search of §12.4 is served with the same filters (the
/// text through [patientIdsFor], dates in the clinic's time zone).
///
/// It also serves customisation (§10) offline: revisions per record (revision 1 is the composed text), the changes
/// applied by [FakeComposer.customize] with the edit policies enforced, `revision_conflict`, the word diff, reset and
/// review proposals.
class FakeConsentRepository implements ConsentRepository, CustomizationRepository {
  FakeConsentRepository({
    required this.patient,
    this.nationalIdOf,
    required this.scope,
    this.latencyMs = 400,
    this.composer = const FakeComposer(),
    this.pageSize = 20,
    DateTime Function()? now,
    bool seed = true,
    bool history = false,
    this.patientIdsFor,
  }) : _now = now ?? DateTime.now {
    if (seed) _seed();
    if (history) _seedHistory();
  }

  /// The patients a search text finds, as `GET /dc/patients/search` would (the fake patient repository's search), so
  /// the records search matches patients the same way (§12.4). Without it, the text is matched against names.
  final Future<Set<String>> Function(String q)? patientIdsFor;

  /// Looks a patient up (the fake patient repository), for the header.
  final Future<Patient> Function(String id) patient;

  /// The full national ID for the document header (§9.5: shown in full there); the patient API only returns the
  /// last four, so the fake patient repository answers this directly.
  final String? Function(String patientId)? nationalIdOf;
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

  /// The proposals sent for review, for the tests: (consent id, block keys, note).
  final List<(String, List<String>, String)> proposals = [];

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
    _validateSearch(query);
    final text = query.q?.trim() ?? '';
    final patients = text.isEmpty ? null : await _patientsFor(text);
    final all = [
      for (final r in _sorted(query.sort))
        // `sort=signed_at` lists only records with a signing time.
        if ((query.sort != ConsentSort.signedAt || r.consent.summary.signedAt != null) && _matches(r, query, text, patients)) r.consent.summary,
    ];
    final start = int.tryParse(cursor ?? '') ?? 0;
    final end = (start + pageSize).clamp(0, all.length);
    return ConsentPage(items: all.sublist(start.clamp(0, all.length), end), nextCursor: end < all.length ? '$end' : null);
  }

  @override
  Future<List<ConsentSummary>> patientConsents(String patientId) async {
    await _delay();
    return [
      for (final r in _sorted(ConsentSort.createdAt))
        if (r.consent.summary.patientId == patientId) r.consent.summary,
    ];
  }

  /// Newest first by [sort]; by `signed_at`, records never signed come last, newest created first.
  List<FakeConsentRecord> _sorted(ConsentSort sort) {
    final indexed = _records.indexed.toList();
    int byDate(DateTime? a, DateTime? b) => a == null
        ? (b == null ? 0 : 1)
        : b == null
        ? -1
        : b.compareTo(a);
    indexed.sort((a, b) {
      final x = a.$2.consent.summary;
      final y = b.$2.consent.summary;
      var c = sort == ConsentSort.signedAt ? byDate(x.signedAt, y.signedAt) : 0;
      if (c == 0) c = byDate(x.createdAt, y.createdAt);
      return c == 0 ? b.$1.compareTo(a.$1) : c;
    });
    return [for (final (_, r) in indexed) r];
  }

  Future<Set<String>?> _patientsFor(String text) async {
    if (_numberLike.hasMatch(text)) return const {};
    final lookup = patientIdsFor;
    if (lookup == null) return null;
    return lookup(text);
  }

  /// A consent number with at least its year (`DC-2026`, `DC-2026-0001`, `DC-2026-000123-GA`): matched by prefix only.
  static final _numberLike = RegExp(r'^DC-\d{4}', caseSensitive: false);

  /// The server's 422s for ranges that end before they start (§12.4).
  static void _validateSearch(ConsentQuery q) {
    bool before(DateTime? to, DateTime? from) =>
        to != null && from != null && DateTime(to.year, to.month, to.day).isBefore(DateTime(from.year, from.month, from.day));
    final codes = <String, List<String>>{
      if (before(q.createdTo, q.createdFrom)) 'to': ['after_or_equal'],
      if (before(q.signedTo, q.signedFrom)) 'signed_to': ['after_or_equal'],
      if (q.ageMin != null && q.ageMax != null && q.ageMax! < q.ageMin!) 'age_max': ['gte'],
    };
    if (codes.isNotEmpty) throw FakeComposer.validation(codes.keys.first, codes.values.first.first);
  }

  /// The clinic's time zone, for the date filters (the fake clinics are all in Riyadh, UTC+3).
  static DateTime _clinicDay(DateTime utc) {
    final t = utc.toUtc().add(const Duration(hours: 3));
    return DateTime.utc(t.year, t.month, t.day);
  }

  static bool _inDays(DateTime? at, DateTime? from, DateTime? to) {
    if (from == null && to == null) return true;
    if (at == null) return false;
    final day = _clinicDay(at);
    if (from != null && day.isBefore(DateTime.utc(from.year, from.month, from.day))) return false;
    if (to != null && day.isAfter(DateTime.utc(to.year, to.month, to.day))) return false;
    return true;
  }

  bool _matches(FakeConsentRecord r, ConsentQuery q, String text, Set<String>? patients) {
    final c = r.consent;
    final s = c.summary;
    if (text.isNotEmpty) {
      final byNumber = s.number.toUpperCase().startsWith(text.toUpperCase());
      final byPatient = patients == null
          ? text.toLowerCase().split(RegExp(r'\s+')).every((w) => s.patientName.toLowerCase().contains(w))
          : patients.contains(s.patientId);
      if (!byNumber && !byPatient) return false;
    }
    if (q.statuses.isNotEmpty && !q.statuses.contains(s.status)) return false;
    if (q.kinds.isNotEmpty && !q.kinds.contains(s.kind)) return false;
    if (q.patientId != null && s.patientId != q.patientId) return false;
    if (q.procedureId != null && !c.procedures.any((p) => p.procedureId == q.procedureId)) return false;
    if (q.specialtyId != null && !_procedures(r).any((p) => _specialtyOf(p.procedureId) == q.specialtyId)) return false;
    if (!_inDays(s.createdAt, q.createdFrom, q.createdTo)) return false;
    if (!_inDays(s.signedAt, q.signedFrom, q.signedTo)) return false;
    // True: the record has a GA record under it.
    if (q.hasGa != null && (s.gaConsentId != null) != q.hasGa) return false;
    if (q.ageMin != null || q.ageMax != null) {
      final age = r.patient?.age;
      if (age == null || (q.ageMin != null && age < q.ageMin!) || (q.ageMax != null && age > q.ageMax!)) return false;
    }
    return true;
  }

  /// A record's procedures for the specialty filter: a GA record takes its treatment record's.
  List<ConsentProcedure> _procedures(FakeConsentRecord r) {
    final parent = r.consent.summary.kind == ConsentKind.ga ? r.consent.summary.parentId : null;
    if (parent == null) return r.consent.procedures;
    return _records.where((x) => x.consent.id == parent).firstOrNull?.consent.procedures ?? const [];
  }

  static String? _specialtyOf(String procedureId) => fakeProcedures.where((p) => p.$1 == procedureId).firstOrNull?.$2;

  @override
  Future<Consent> get(String id) async {
    await _delay();
    return withChildren(_find(id).consent);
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

  // ---- Customisation (§10) ----

  ({String id, String name}) _author() {
    final s = scope();
    return (id: s.doctorId, name: s.doctorName.isEmpty ? 'الطبيب' : s.doctorName);
  }

  @override
  Future<List<CustomizationRevision>> revisions(String consentId) async {
    await _delay();
    final r = _find(consentId);
    return [
      for (final v in r.revisions)
        CustomizationRevision(
          revisionNo: v.no,
          mode: v.mode,
          authorId: v.authorId,
          authorName: v.authorName,
          createdAt: v.at,
          isCurrent: v.no == r.current.no,
          changesCount: v.rows.length,
        ),
    ];
  }

  @override
  Future<CustomizationResult> save(
    String consentId, {
    required int baseRevisionNo,
    CustomizationMode mode = CustomizationMode.savedVersion,
    required List<ContentChange> changes,
  }) async {
    await _delay();
    final r = _find(consentId);
    _checkWritable(r, baseRevisionNo);
    final invalid = ChangeRules.validate(changes);
    if (invalid.isNotEmpty) throw _validation(invalid);
    final applied = composer.customize(r.document.blocks, changes, firstAdditionNo: r.additions + 1, mode: mode);
    if (applied.errors.isNotEmpty) {
      throw ApiError(
        applied.errors.first.code,
        'تعذّر تطبيق بعض التغييرات.',
        status: 422,
        details: {
          'changes': [
            for (final e in applied.errors) {'index': e.index, 'code': e.code, 'message': 'تعذّر تطبيق هذا التغيير.'},
          ],
        },
      );
    }
    for (final key in applied.changeKeys) {
      final n = key == null ? null : ChangeRules.additionNo(key);
      if (n != null && n > r.additions) r.additions = n;
    }
    final author = _author();
    final at = _now().toUtc();
    final no = r.current.no + 1;
    final rows = [
      for (final a in applied.rows)
        ChangeRow(
          revisionNo: no,
          op: a.type,
          key: a.key,
          lang: a.lang,
          before: a.before,
          after: a.after,
          reason: a.reason,
          authorName: author.name,
          createdAt: at,
          reviewFlag: a.reviewFlag,
        ),
    ];
    _addRevision(r, mode, applied.blocks, rows, at);
    return CustomizationResult(
      revisionNo: no,
      document: r.document,
      warnings: [for (final key in applied.warnings) CustomizationWarning(key: key)],
    );
  }

  /// Draft only (409 `consent_not_draft`), and [baseRevisionNo] must be current (409 `revision_conflict`).
  void _checkWritable(FakeConsentRecord r, int? baseRevisionNo) {
    if (!r.consent.isDraft) throw ApiError('consent_not_draft', 'لم يعد هذا الإقرار مسودة.', status: 409, details: {'status': r.consent.summary.status.code});
    if (baseRevisionNo != null && baseRevisionNo != r.current.no) {
      throw ApiError('revision_conflict', 'تغيّر نص الإقرار منذ فتحه. أعد تحميله.', status: 409, details: {'current_revision_no': r.current.no});
    }
  }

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

  @override
  Future<CustomizationDiff> diff(String consentId, {int? from, int? to}) async {
    await _delay();
    final r = _find(consentId);
    FakeRevision revision(int no, String field) => r.revisions.where((v) => v.no == no).firstOrNull ?? (throw FakeComposer.validation(field, 'not_found'));
    var a = revision(from ?? 1, 'from');
    var b = revision(to ?? r.current.no, 'to');
    // Either order works.
    if (a.no > b.no) (a, b) = (b, a);
    return CustomizationDiff(
      blocks: composer.diff(a.blocks, b.blocks),
      changes: [
        for (final v in r.revisions)
          if (v.no > a.no && v.no <= b.no) ...v.rows,
      ],
    );
  }

  @override
  Future<CustomizationResult> reset(String consentId, {int? baseRevisionNo}) async {
    await _delay();
    final r = _find(consentId);
    _checkWritable(r, baseRevisionNo);
    final at = _now().toUtc();
    final no = r.current.no + 1;
    // Stored as a saved version; the additions numbers stay taken.
    _addRevision(r, CustomizationMode.savedVersion, r.revisions.first.blocks, const [], at);
    return CustomizationResult(revisionNo: no, document: r.document);
  }

  @override
  Future<String> submitForReview(String consentId, {required List<String> blockKeys, String? note}) async {
    await _delay();
    final r = _find(consentId);
    final codes = <String, List<String>>{};
    if (blockKeys.isEmpty) codes['block_keys'] = ['required'];
    if (blockKeys.length > 30) codes['block_keys'] = ['max'];
    if ((note?.trim().length ?? 0) > 500) codes['note'] = ['max'];
    final changed = {for (final d in composer.diff(r.revisions.first.blocks, r.document.blocks)) d.key};
    final templates = <String?>{};
    for (final (i, key) in blockKeys.indexed) {
      final block = r.document.blocks.where((b) => b.key == key).firstOrNull;
      final code = block == null
          ? 'not_found'
          : ChangeRules.isAddition(key)
          ? 'not_proposable'
          : !changed.contains(key)
          ? 'unchanged'
          : null;
      if (code != null) {
        codes['block_keys.$i'] = [code];
      } else {
        templates.add(block!.source.templateId);
      }
    }
    if (templates.length > 1) codes['block_keys'] = ['mixed_templates'];
    if (codes.isNotEmpty) throw _validation(codes);
    proposals.add((consentId, blockKeys, note?.trim() ?? ''));
    return 'prop-${proposals.length}';
  }

  void _addRevision(FakeConsentRecord r, CustomizationMode mode, List<ConsentBlock> blocks, List<ChangeRow> rows, DateTime at) {
    final author = _author();
    final no = r.current.no + 1;
    r.revisions.add(FakeRevision(no: no, mode: mode, authorId: author.id, authorName: author.name, at: at, blocks: blocks, rows: rows));
    r.document = r.document.copyWith(revisionNo: no, blocks: blocks);
    r.consent = r.consent.copyWith(
      currentRevisionNo: no,
      summary: r.consent.summary.copyWith(updatedAt: at),
    );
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

  // ---- After signing (§12): used by the fake signing and lifecycle repositories ----

  /// Every record, oldest first.
  Iterable<FakeConsentRecord> get records => _records;

  /// [c] as `GET` returns it: with the GA, withdrawal and addendum records hanging off it (`children`, §12.1).
  Consent withChildren(Consent c) => c.copyWith(
    children: [
      for (final r in _records)
        if (r.consent.summary.parentId == c.id)
          ConsentChild(id: r.consent.id, number: r.consent.summary.number, kind: r.consent.summary.kind, status: r.consent.summary.status),
    ],
  );

  /// Changes a record as the server's finalisation and lifecycle routes do.
  void update(String id, Consent Function(Consent c) change) {
    final r = _find(id);
    final changed = change(r.consent);
    r.consent = changed.copyWith(summary: changed.summary.copyWith(updatedAt: _now().toUtc()));
  }

  /// A new record composed from [input] like `POST /dc/consents` (for a corrected consent).
  Future<FakeConsentRecord> composeRecord(NewConsent input) async {
    final Patient p;
    try {
      p = await patient(input.patientId);
    } on ApiError catch (e) {
      if (e.status == 404) throw FakeComposer.validation('patient_id', 'not_found');
      rethrow;
    }
    return _make(input, p, _now().toUtc());
  }

  /// A withdrawal or addendum of the signed [parent] (§12.3): same patient, doctor and clinic, a new number, status
  /// `draft`, revision 1 made of [blocks], and the parent's number and signing date in the header.
  FakeConsentRecord addFollowUp(FakeConsentRecord parent, {required ConsentKind kind, required (String, String) title, required List<ConsentBlock> blocks}) {
    final at = _now().toUtc();
    final id = 'cs-${++_ids}';
    final number = 'DC-${at.year}-${(++_sequence).toString().padLeft(6, '0')}';
    final p = parent.consent;
    final consent = Consent(
      summary: ConsentSummary(
        id: id,
        number: number,
        kind: kind,
        patientId: p.summary.patientId,
        patientName: p.summary.patientName,
        parentId: p.id,
        createdAt: at,
        updatedAt: at,
      ),
      doctorId: p.doctorId,
      doctorName: p.doctorName,
      clinicId: p.clinicId,
      clinicNameAr: p.clinicNameAr,
      clinicNameEn: p.clinicNameEn,
      isMinor: p.isMinor,
      languageLayout: p.languageLayout,
      department: p.department,
      // As the server (§12.3): no procedures, no identity source, no GA record of their own.
      clinicTimezone: p.clinicTimezone,
    );
    final h = parent.document.header;
    final document = ConsentDocument(
      consentId: id,
      number: number,
      layout: p.languageLayout,
      header: h.copyWith(
        titleAr: title.$1,
        titleEn: title.$2,
        date: '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}',
        procedures: const [],
        parentNumber: p.summary.number,
        parentSignedAt: p.signedAt,
      ),
      blocks: blocks,
    );
    final record = FakeConsentRecord(consent, document);
    if (blocks.any((b) => b.key == 'x1')) record.additions = 1;
    _records.add(record);
    return record;
  }

  /// A new current revision, as a customisation from another device would make (for the stale-revision tests).
  void bumpRevision(String id) {
    final r = _find(id);
    _addRevision(r, CustomizationMode.savedVersion, r.document.blocks, const [], _now().toUtc());
  }

  FakeConsentRecord _find(String id) =>
      _records.where((r) => r.consent.id == id).firstOrNull ?? (throw const ApiError('not_found', 'العنصر المطلوب غير موجود.', status: 404));

  /// As the server: trimmed, runs of whitespace collapsed, blank is none.
  static String? _department(String? v) {
    final t = (v ?? '').trim().replaceAll(RegExp(r'\s+'), ' ');
    return t.isEmpty ? null : t;
  }

  FakeConsentRecord _make(NewConsent input, Patient p, DateTime at) {
    final composed = composer.compose(input);
    final s = scope();
    final number = 'DC-${at.year}-${(++_sequence).toString().padLeft(6, '0')}';
    final id = 'cs-${++_ids}';
    final gaId = input.gaPlanned ? 'cs-${++_ids}' : null;
    final headerProcedures = [
      for (final cp in composed.procedures)
        HeaderProcedure(
          nameAr: cp.nameAr,
          nameEn: cp.nameEn,
          placeholders: cp.placeholders,
          fields: [for (final f in cp.templateFields) HeaderField.resolve(f, cp.fields[f.key])],
        ),
    ];
    final general = input.kind == ConsentKind.general ? fakeAllTemplates.where((t) => t.$1 == input.generalTemplateId).firstOrNull : null;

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
      generalTemplate: c.generalTemplate,
      fields: c.generalTemplate == null ? const {} : input.fields,
      templateFields: c.generalTemplate?.fields ?? const [],
      localAnaesthesia: kind != ConsentKind.ga && input.localAnaesthesia,
      radiography: kind != ConsentKind.ga && input.radiography,
      gaPlanned: input.gaPlanned,
      isMinor: input.isMinor,
      languageLayout: input.languageLayout,
      department: _department(input.department),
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
        patientNationalId: nationalIdOf?.call(p.id),
        patientNationalIdLast4: nationalIdOf == null ? p.nationalIdLast4 : null,
        patientFileNo: p.fileNo,
        patientMobileMasked: p.maskedMobile,
        patientMobileOwner: p.mobileOwner,
        patientAge: p.age,
        patientSex: p.sex,
        department: _department(input.department),
        date: '${at.year}-${at.month.toString().padLeft(2, '0')}-${at.day.toString().padLeft(2, '0')}',
        titleAr: title.$1,
        titleEn: title.$2,
        procedures: headerProcedures,
        fields: [for (final f in c.generalTemplate?.fields ?? const <TemplateField>[]) HeaderField.resolve(f, input.fields[f.key])],
      ),
      blocks: c.blocks,
    );

    final main = consent(id, number, input.kind, composed, ga: gaId);
    final record = FakeConsentRecord(main, document(main, composed, general == null ? _treatmentTitle : (general.$6, general.$7)), patient: p);
    _records.add(record);
    if (gaId != null) {
      final gaComposed = composer.composeGa(input);
      final ga = consent(gaId, '$number-GA', ConsentKind.ga, gaComposed, parent: id);
      _records.add(FakeConsentRecord(ga, document(ga, gaComposed, _gaTitle), patient: p));
    }
    return record;
  }

  static const _treatmentTitle = ('إقرار موافقة مستنيرة', 'Informed consent');
  static const _gaTitle = ('إقرار التخدير العام', 'General anaesthesia consent');

  /// Synthetic drafts for the demo, for patients of the fake patient repository.
  void _seed() {
    const seeds = <(Patient, NewConsent, String)>[
      (
        Patient(id: 'p-004', fullName: 'نورة سعد العتيبي', nationalIdLast4: '8123', fileNo: 'F11203', mobileLast4: '0203', age: 29),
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
        Patient(id: 'p-001', fullName: 'محمد عبدالله القحطاني', nationalIdLast4: '5678', fileNo: 'F10442', mobileLast4: '0200', age: 42),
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
        Patient(
          id: 'p-006',
          fullName: 'سارة خالد الغامدي',
          nationalIdLast4: '2345',
          fileNo: 'F11455',
          mobileLast4: '0205',
          mobileOwner: MobileOwner.guardian,
          age: 9,
        ),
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

  /// Older synthetic records for the demo's search (§12.4): signed, declined, withdrawn, superseded and waiting ones,
  /// for patients of the fake patient repository, numbered before the drafts above.
  void _seedHistory() {
    const people = <String, Patient>{
      'p-005': Patient(id: 'p-005', fullName: 'عبدالعزيز فهد الدوسري', nationalIdLast4: '1234', fileNo: 'F11298', mobileLast4: '0204', age: 51),
      'p-008': Patient(id: 'p-008', fullName: 'هيفاء عبدالله الزهراني', nationalIdLast4: '4567', fileNo: 'F11872', mobileLast4: '0207', age: 38),
      'p-011': Patient(id: 'p-011', fullName: 'خالد عمر باوزير', nationalIdLast4: '7890', fileNo: 'F12299', mobileLast4: '0210', age: 47),
      'p-014': Patient(id: 'p-014', fullName: 'لطيفة حمد القرني', nationalIdLast4: '0123', fileNo: 'F12601', mobileLast4: '0213', age: 62),
      'p-019': Patient(id: 'p-019', fullName: 'ماجد صالح الجهني', nationalIdLast4: '4567', fileNo: 'F13180', mobileLast4: '0218', age: 33),
      'p-020': Patient(id: 'p-020', fullName: 'دانة طلال العمري', nationalIdLast4: '5678', fileNo: 'F13215', mobileLast4: '0219', age: 24),
      'p-022': Patient(
        id: 'p-022',
        fullName: 'شهد وليد المالكي',
        nationalIdLast4: '8901',
        fileNo: 'F13420',
        mobileLast4: '0221',
        mobileOwner: MobileOwner.guardian,
        age: 16,
      ),
      'p-009': Patient(id: 'p-009', fullName: 'تركي سلطان المطيري', nationalIdLast4: '5678', fileNo: 'F12010', mobileLast4: '0208'),
      'p-004': Patient(id: 'p-004', fullName: 'نورة سعد العتيبي', nationalIdLast4: '8123', fileNo: 'F11203', mobileLast4: '0203', age: 29),
    };
    // (patient, procedure, GA planned, created, status, signed)
    const rows = <(String, String, bool, String, ConsentStatus, String?)>[
      ('p-005', 'pr-ENDO-RCT', false, '2026-11-03T07:30:00Z', ConsentStatus.signed, '2026-11-03T08:10:00Z'),
      ('p-008', 'pr-PERIO-DEEP-CLEANING', false, '2026-11-06T09:15:00Z', ConsentStatus.signed, '2026-11-06T09:52:00Z'),
      ('p-011', 'pr-GEN-EXTRACTION', true, '2026-11-10T06:40:00Z', ConsentStatus.signed, '2026-11-10T07:25:00Z'),
      ('p-014', 'pr-ENDO-RCT', false, '2026-11-13T10:05:00Z', ConsentStatus.withdrawn, '2026-11-13T10:40:00Z'),
      ('p-019', 'pr-GEN-EXTRACTION', false, '2026-11-18T08:00:00Z', ConsentStatus.declined, null),
      ('p-020', 'pr-PERIO-DEEP-CLEANING', false, '2026-11-22T11:20:00Z', ConsentStatus.signed, '2026-11-22T11:58:00Z'),
      ('p-022', 'pr-ENDO-RCT', false, '2026-11-26T13:10:00Z', ConsentStatus.superseded, '2026-11-26T13:44:00Z'),
      ('p-022', 'pr-ENDO-RCT', false, '2026-11-29T07:45:00Z', ConsentStatus.signed, '2026-11-29T08:20:00Z'),
      ('p-009', 'pr-GEN-EXTRACTION', false, '2026-12-02T09:30:00Z', ConsentStatus.awaitingDoctorFinalization, null),
      ('p-005', 'pr-PERIO-DEEP-CLEANING', false, '2026-12-07T06:55:00Z', ConsentStatus.signed, '2026-12-07T07:31:00Z'),
      ('p-004', 'pr-GEN-EXTRACTION', false, '2026-12-09T10:10:00Z', ConsentStatus.awaitingSignature, null),
      ('p-008', 'pr-ENDO-RCT', false, '2026-12-11T12:00:00Z', ConsentStatus.signed, '2026-12-11T12:36:00Z'),
    ];
    var no = 40;
    for (final (patientId, procedureId, ga, created, status, signed) in rows) {
      final p = people[patientId]!;
      final at = DateTime.parse(created);
      final record = _make(
        NewConsent(
          patientId: patientId,
          procedures: [
            NewConsentProcedure(
              procedureId: procedureId,
              placeholders: procedureId == 'pr-PERIO-DEEP-CLEANING'
                  ? const ProcedurePlaceholders(area: 'الفك العلوي')
                  : const ProcedurePlaceholders(tooth: '46'),
            ),
          ],
          localAnaesthesia: true,
          radiography: procedureId != 'pr-PERIO-DEEP-CLEANING',
          gaPlanned: ga,
          isMinor: (p.age ?? 99) < 18,
        ),
        p,
        at,
      );
      final number = 'DC-2026-${(++no).toString().padLeft(6, '0')}';
      final signedAt = signed == null ? null : DateTime.parse(signed);
      for (final r in _records.where((r) => r.consent.id == record.consent.id || r.consent.summary.parentId == record.consent.id)) {
        final n = r.consent.summary.kind == ConsentKind.ga ? '$number-GA' : number;
        r.consent = r.consent.copyWith(
          signedAt: signedAt,
          summary: r.consent.summary.copyWith(number: n, status: status, signedAt: signedAt, updatedAt: signedAt ?? at),
        );
        r.document = r.document.copyWith(number: n);
      }
    }
  }
}

/// One fake record: the record, its current document, its revisions, and the revisions a preview was opened for.
class FakeConsentRecord {
  FakeConsentRecord(this.consent, this.document, {this.patient})
    : revisions = [
        FakeRevision(
          no: 1,
          mode: CustomizationMode.composed,
          authorId: consent.doctorId,
          authorName: consent.doctorName,
          at: consent.summary.createdAt,
          blocks: document.blocks,
        ),
      ];

  Consent consent;

  /// The patient as the record was made for (the age filter reads it).
  final Patient? patient;

  /// The current revision, composed for display.
  ConsentDocument document;

  /// Revision 1 (the composed text) and every saved or reset revision after it; the last is current.
  final List<FakeRevision> revisions;

  /// The highest `x<n>` given to an additions block so far: numbers are never reused, even after a removal.
  int additions = 0;

  final Set<int> previewedRevisions = {};

  /// Set by finalisation (§12.1): the snapshot, the stored files and the verification code.
  FakeSigned? signed;

  /// For the tests: the record's event chain no longer checks out.
  bool chainBroken = false;

  FakeRevision get current => revisions.last;
}

/// What finalisation stored for a fake record: the document as signed (never recomposed), the PDF and the JSON
/// export, with the hash taken when the PDF was stored.
class FakeSigned {
  FakeSigned({required this.snapshot, required this.pdf, required this.json, required this.pdfSha256, required this.verificationCode, required this.signedAt});

  final ConsentDocument snapshot;

  /// The stored bytes; a test may replace them to see the verification fail.
  Uint8List pdf;
  final Uint8List json;
  final String pdfSha256;
  final String verificationCode;
  final DateTime signedAt;
}

/// One stored revision of a fake record.
class FakeRevision {
  FakeRevision({required this.no, required this.mode, this.authorId, required this.authorName, this.at, required this.blocks, this.rows = const []});

  final int no;
  final CustomizationMode mode;
  final String? authorId;
  final String authorName;
  final DateTime? at;
  final List<ConsentBlock> blocks;
  final List<ChangeRow> rows;
}
