import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/fake/fake_latency.dart';

import '../domain/mobile.dart';
import '../domain/patient.dart';
import '../domain/patient_query.dart';

/// Fake mode (`MOCK_DATA`): about 30 synthetic patients, invented names and identifiers only. It behaves like the API
/// of docs/dental-consent-api.md §4: exact national-ID and file-number search, name search by word prefix (every word
/// of 3 letters or more must match), mobile search (§9.2 tier 0; a number may be shared), the three duplicate
/// outcomes, both 409s and the 422s of the new required fields. Patients added in a session stay until the app is
/// closed.
class FakePatientRepository implements PatientRepository {
  FakePatientRepository({this.latency = const Duration(milliseconds: 350)}) {
    for (final (i, (name, nationalId, fileNo, consents, mobile, age, owner)) in _seed.indexed) {
      final id = 'p-${(i + 1).toString().padLeft(3, '0')}';
      _patients.add(
        _Row(
          id,
          name,
          nationalId,
          fileNo == null ? null : normaliseIdentifier(fileNo),
          consents,
          DateTime.utc(2026, 11, 1 + i % 28, 9 + i % 8),
          mobile: SaudiMobile.normalise(mobile),
          owner: owner,
          age: age,
        ),
      );
    }
  }

  final Duration latency;
  final List<_Row> _patients = [];
  int _next = 900;

  /// For the demo and the tests: an existing national ID, an existing file number (as typed; stored as `F20931`, as
  /// the API normalises it), and a name with look-alikes.
  static const demoNationalId = '1012345678';
  static const demoFileNo = 'F-20931';
  static const demoSimilarName = 'محمد عبدالله القحطاني';

  /// The mobile of p-002 and p-003 (shared, as a family's may be).
  static const demoSharedMobile = '0500000201';

  /// (full name, national ID or null, file number or null, consents, mobile, age or null, whose mobile). Synthetic:
  /// mobiles are `05000002xx`; p-002 and p-003 share one, as family members may. Minors carry a guardian's number.
  static const _seed = <(String, String?, String?, int, String, int?, MobileOwner)>[
    ('محمد عبدالله القحطاني', demoNationalId, 'F-10442', 3, '0500000200', 42, MobileOwner.patient),
    ('محمد عبدالله الشهري', '1023456781', demoFileNo, 1, '0500000201', 35, MobileOwner.patient),
    ('محمد عبدالرحمن القحطاني', '1034567812', 'F-10587', 0, '0500000201', null, MobileOwner.patient),
    ('نورة سعد العتيبي', '1045678123', 'F-11203', 2, '0500000203', 29, MobileOwner.patient),
    ('عبدالعزيز فهد الدوسري', '1056781234', 'F-11298', 5, '0500000204', 51, MobileOwner.patient),
    ('سارة خالد الغامدي', '1067812345', 'F-11455', 1, '0500000205', 9, MobileOwner.guardian),
    ('فيصل ناصر الحربي', '1078123456', null, 0, '0500000206', null, MobileOwner.patient),
    ('هيفاء عبدالله الزهراني', '1081234567', 'F-11872', 4, '0500000207', 38, MobileOwner.patient),
    ('تركي سلطان المطيري', '1092345678', 'F-12010', 1, '0500000208', null, MobileOwner.patient),
    ('ريم إبراهيم السبيعي', '1103456789', 'F-12134', 0, '0500000209', 14, MobileOwner.guardian),
    ('خالد عمر باوزير', '2014567890', 'F-12299', 2, '0500000210', 47, MobileOwner.patient),
    ('أمل يوسف الشمري', '1115678901', 'F-12350', 1, '0500000211', null, MobileOwner.patient),
    ('بندر ماجد العنزي', '1126789012', null, 0, '0500000212', null, MobileOwner.patient),
    ('لطيفة حمد القرني', '1137890123', 'F-12601', 3, '0500000213', 62, MobileOwner.patient),
    ('يوسف علي الأحمدي', '1148901234', 'F-12777', 0, '0500000214', null, MobileOwner.patient),
    ('منيرة سليمان البقمي', null, 'F-12808', 1, '0500000215', 7, MobileOwner.guardian),
    ('سلمان راشد الرشيدي', '1159012345', 'F-12941', 2, '0500000216', null, MobileOwner.patient),
    ('جواهر محمد آل سعود الحمدان', '1160123456', 'F-13022', 0, '0500000217', null, MobileOwner.patient),
    ('ماجد صالح الجهني', '1171234567', 'F-13180', 6, '0500000218', 33, MobileOwner.patient),
    ('دانة طلال العمري', '1182345678', 'F-13215', 1, '0500000219', 24, MobileOwner.patient),
    ('عبدالله حسن عسيري', '1193456789', 'F-13399', 0, '0500000220', null, MobileOwner.patient),
    ('شهد وليد المالكي', '2025678901', 'F-13420', 2, '0500000221', 16, MobileOwner.guardian),
    ('نايف مشعل الشريف', '1204567890', null, 1, '0500000222', null, MobileOwner.patient),
    ('العنود بدر الخالدي', '1215678902', 'F-13688', 0, '0500000223', null, MobileOwner.patient),
    ('عمر زياد الفيفي', '1226789013', 'F-13702', 3, '0500000224', 40, MobileOwner.patient),
    ('رهف أحمد الصاعدي', '1237890124', 'F-13855', 0, '0500000225', null, MobileOwner.patient),
    ('سعود ثامر القحطاني', '1248901235', 'F-13910', 1, '0500000226', 58, MobileOwner.patient),
    ('حصة مبارك الهاجري', '1259012346', 'F-14003', 2, '0500000227', null, MobileOwner.patient),
    ('إبراهيم سامي اليامي', '1260123457', 'F-14127', 0, '0500000228', 31, MobileOwner.patient),
    ('Sarah Ahmed Al-Harbi', '2036789012', 'F-14250', 1, '0500000229', null, MobileOwner.patient),
  ];

  @override
  Future<List<Patient>> search(String query, {int? age}) async {
    await _delay();
    final found = _search(query);
    return age == null
        ? found
        : [
            for (final p in found)
              if (p.age == age) p,
          ];
  }

  /// The kept sheets of a few seeded patients (`fake:` links, drawn on the device), newest first.
  @override
  Future<List<ExamSheet>> examSheets(String patientId) async {
    await _delay();
    if (!_patients.any((p) => p.id == patientId)) throw const ApiError('not_found', 'غير موجود.', status: 404);
    return [
      for (final (i, at) in (_sheets[patientId] ?? const <String>[]).indexed)
        ExamSheet(id: 'es-$patientId-$i', url: 'fake:sheet-$i', createdAt: DateTime.parse(at)),
    ];
  }

  static const _sheets = {
    'p-001': ['2026-12-16T09:58:00Z', '2026-10-02T08:12:00Z'],
    'p-004': ['2026-12-14T08:11:00Z', '2026-12-09T10:02:00Z'],
    'p-005': ['2026-12-07T06:47:00Z'],
    'p-006': ['2026-12-17T12:31:00Z'],
    'p-008': ['2026-12-11T11:52:00Z'],
  };

  List<Patient> _search(String query) {
    final q = PatientQuery.parse(query);
    switch (q.type) {
      case PatientQueryType.mobile:
        final mobile = SaudiMobile.normalise(q.value);
        return [for (final p in _patients.where((p) => p.mobile != null && p.mobile == mobile)) p.toPatient()];
      case PatientQueryType.nationalId:
        return [for (final p in _patients.where((p) => p.nationalId == q.value)) p.toPatient()];
      case PatientQueryType.fileNo:
        return [for (final p in _patients.where((p) => p.fileNo == normaliseIdentifier(q.value))) p.toPatient()];
      case PatientQueryType.empty || PatientQueryType.tooShort:
        return const [];
      case PatientQueryType.name:
        break;
    }
    final words = _tokens(q.value);
    if (words.isEmpty) return const [];
    return [
      for (final p in _patients)
        if (_hits(words, p.name) == words.length) p.toPatient(),
    ].take(20).toList();
  }

  @override
  Future<Patient> get(String id) async {
    await _delay();
    final row = _patients.where((p) => p.id == id).firstOrNull;
    if (row == null) throw const ApiError('not_found', 'غير موجود.', status: 404);
    return row.toPatient(detail: true);
  }

  /// The full national ID, for the fake consent document's header (§9.5); never part of a patient answer.
  String? nationalIdOf(String id) => _patients.where((p) => p.id == id).firstOrNull?.nationalId;

  @override
  Future<PatientMatch> match(NewPatient patient) async {
    await _delay();
    final byId = patient.nationalId == null ? null : _patients.where((p) => p.nationalId == patient.nationalId).firstOrNull;
    final byFile = patient.fileNo == null ? null : _patients.where((p) => p.fileNo == normaliseIdentifier(patient.fileNo!)).firstOrNull;
    // As the API: every word of a one- or two-word name, all but one word of a longer one; closest first, at most 5.
    final words = _tokens(patient.fullName);
    final needed = words.length <= 2 ? words.length : words.length - 1;
    final byName = needed == 0
        ? const <_Row>[]
        : (_patients.where((p) => p != byId && p != byFile && _hits(words, p.name) >= needed).toList()
                ..sort((a, b) => _hits(words, b.name).compareTo(_hits(words, a.name))))
              .take(5)
              .toList();
    // The mobile is not unique (families share numbers): every other patient with it, at most 5.
    final mobile = patient.mobile == null ? null : SaudiMobile.normalise(patient.mobile!);
    final byMobile = mobile == null ? const <_Row>[] : _patients.where((p) => p != byId && p != byFile && p.mobile == mobile).take(5).toList();
    return PatientMatch(
      nationalIdMatch: byId?.toPatient(),
      fileNoMatch: byFile?.toPatient(),
      mobileMatches: [for (final p in byMobile) p.toPatient()],
      nameMatches: [for (final p in byName) p.toPatient()],
    );
  }

  @override
  Future<Patient> create(NewPatient patient, {bool confirmFileNoDuplicate = false}) async {
    await _delay();
    _validate(patient);
    final byId = patient.nationalId == null ? null : _patients.where((p) => p.nationalId == patient.nationalId).firstOrNull;
    if (byId != null) throw PatientConflict(PatientConflict.duplicate, byId.id);
    final fileNo = patient.fileNo == null ? null : normaliseIdentifier(patient.fileNo!);
    final byFile = fileNo == null ? null : _patients.where((p) => p.fileNo == fileNo).firstOrNull;
    if (byFile != null && !confirmFileNoDuplicate) throw PatientConflict(PatientConflict.fileNoExists, byFile.id);
    final row = _Row(
      'p-${_next++}',
      patient.fullName,
      patient.nationalId,
      fileNo,
      0,
      DateTime.now().toUtc(),
      mobile: SaudiMobile.normalise(patient.mobile ?? ''),
      owner: patient.mobileOwner,
      age: patient.age,
      sex: patient.sex,
    );
    _patients.insert(0, row);
    return row.toPatient(detail: true);
  }

  /// The API's 422 `validation_failed` for the rules of §9.2, with the same field codes.
  static void _validate(NewPatient p) {
    final codes = <String, List<String>>{
      if (p.nationalId == null) 'national_id': ['required'] else if (!isValidNationalId(p.nationalId)) 'national_id': ['invalid_format'],
      if (p.mobile == null) 'mobile': ['required'] else if (!SaudiMobile.isValid(p.mobile!)) 'mobile': ['invalid_format'],
      if (p.age != null && (p.age! < 0 || p.age! > NewPatient.maxAge)) 'age': ['between'],
    };
    if (codes.isEmpty) return;
    throw ApiError(
      'validation_failed',
      'تحقق من البيانات المدخلة.',
      status: 422,
      details: {
        'codes': codes,
        'fields': {
          for (final k in codes.keys) k: <String>['قيمة غير صالحة.'],
        },
      },
    );
  }

  Future<void> _delay() => latency == Duration.zero ? Future.value() : fakeLatency(latency.inMilliseconds);

  /// The API's name normalisation (`BlindIndex::normaliseName`): no tashkeel or tatweel, one alef, ta marbuta → ha,
  /// alef maqsura → ya, lower-case Latin, anything else separates words.
  static List<String> _tokens(String name) {
    final n = latinDigits(name)
        .toLowerCase()
        .replaceAll(RegExp('[\u0610-\u061A\u064B-\u065F\u0670\u06D6-\u06ED\u0640]'), '')
        .replaceAll(RegExp('[أإآٱ]'), 'ا')
        .replaceAll('ة', 'ه')
        .replaceAll(RegExp('[ىی]'), 'ي')
        .replaceAll(RegExp(r'[^\p{L}\p{N}]+', unicode: true), ' ')
        .trim();
    return n.isEmpty ? const [] : n.split(' ').toSet().toList();
  }

  /// How many of the typed [words] the stored name matches: a word equal to one of its words, or (3 letters or more)
  /// the start of one, like the API's word and prefix hashes.
  static int _hits(List<String> words, String name) {
    final stored = _tokens(name);
    return words.where((w) => stored.any((t) => t == w || (w.length >= 3 && t.startsWith(w)))).length;
  }
}

class _Row {
  _Row(this.id, this.name, this.nationalId, this.fileNo, this.consents, this.createdAt, {this.mobile, this.owner = MobileOwner.patient, this.age, this.sex});

  final String id;
  final String name;
  final String? nationalId;
  final String? fileNo;
  final int consents;
  final DateTime createdAt;

  /// `+9665XXXXXXXX`.
  final String? mobile;
  final MobileOwner owner;
  final int? age;
  final PatientSex? sex;

  /// As the API answers: lists carry `mobile_last4`; the patient's own page also the masked number.
  Patient toPatient({bool detail = false}) {
    final last4 = mobile?.substring(mobile!.length - 4);
    return Patient(
      id: id,
      fullName: name,
      nationalIdLast4: nationalId?.substring(nationalId!.length - 4),
      fileNo: fileNo,
      mobileLast4: last4,
      mobileMasked: detail && last4 != null ? SaudiMobile.masked(last4) : null,
      mobileOwner: owner,
      age: age,
      sex: sex,
      consentsCount: consents,
      createdAt: createdAt,
    );
  }
}
