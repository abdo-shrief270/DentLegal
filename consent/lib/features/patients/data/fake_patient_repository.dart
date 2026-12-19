import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/fake/fake_latency.dart';

import '../domain/patient.dart';
import '../domain/patient_query.dart';

/// Fake mode (`MOCK_DATA`): about 30 synthetic patients, invented names and identifiers only. It behaves like the API
/// of docs/dental-consent-api.md §4: exact national-ID and file-number search, name search by word prefix (every word
/// of 3 letters or more must match), the three duplicate outcomes and both 409s. Patients added in a session stay
/// until the app is closed.
class FakePatientRepository implements PatientRepository {
  FakePatientRepository({this.latency = const Duration(milliseconds: 350)}) {
    for (final (i, (name, nationalId, fileNo, consents)) in _seed.indexed) {
      final id = 'p-${(i + 1).toString().padLeft(3, '0')}';
      _patients.add(_Row(id, name, nationalId, fileNo == null ? null : normaliseIdentifier(fileNo), consents, DateTime.utc(2026, 11, 1 + i % 28, 9 + i % 8)));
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

  /// (full name, national ID or null, file number or null, consents). Synthetic.
  static const _seed = <(String, String?, String?, int)>[
    ('محمد عبدالله القحطاني', demoNationalId, 'F-10442', 3),
    ('محمد عبدالله الشهري', '1023456781', demoFileNo, 1),
    ('محمد عبدالرحمن القحطاني', '1034567812', 'F-10587', 0),
    ('نورة سعد العتيبي', '1045678123', 'F-11203', 2),
    ('عبدالعزيز فهد الدوسري', '1056781234', 'F-11298', 5),
    ('سارة خالد الغامدي', '1067812345', 'F-11455', 1),
    ('فيصل ناصر الحربي', '1078123456', null, 0),
    ('هيفاء عبدالله الزهراني', '1081234567', 'F-11872', 4),
    ('تركي سلطان المطيري', '1092345678', 'F-12010', 1),
    ('ريم إبراهيم السبيعي', '1103456789', 'F-12134', 0),
    ('خالد عمر باوزير', '2014567890', 'F-12299', 2),
    ('أمل يوسف الشمري', '1115678901', 'F-12350', 1),
    ('بندر ماجد العنزي', '1126789012', null, 0),
    ('لطيفة حمد القرني', '1137890123', 'F-12601', 3),
    ('يوسف علي الأحمدي', '1148901234', 'F-12777', 0),
    ('منيرة سليمان البقمي', null, 'F-12808', 1),
    ('سلمان راشد الرشيدي', '1159012345', 'F-12941', 2),
    ('جواهر محمد آل سعود الحمدان', '1160123456', 'F-13022', 0),
    ('ماجد صالح الجهني', '1171234567', 'F-13180', 6),
    ('دانة طلال العمري', '1182345678', 'F-13215', 1),
    ('عبدالله حسن عسيري', '1193456789', 'F-13399', 0),
    ('شهد وليد المالكي', '2025678901', 'F-13420', 2),
    ('نايف مشعل الشريف', '1204567890', null, 1),
    ('العنود بدر الخالدي', '1215678902', 'F-13688', 0),
    ('عمر زياد الفيفي', '1226789013', 'F-13702', 3),
    ('رهف أحمد الصاعدي', '1237890124', 'F-13855', 0),
    ('سعود ثامر القحطاني', '1248901235', 'F-13910', 1),
    ('حصة مبارك الهاجري', '1259012346', 'F-14003', 2),
    ('إبراهيم سامي اليامي', '1260123457', 'F-14127', 0),
    ('Sarah Ahmed Al-Harbi', '2036789012', 'F-14250', 1),
  ];

  @override
  Future<List<Patient>> search(String query) async {
    await _delay();
    final q = PatientQuery.parse(query);
    switch (q.type) {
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
    return row.toPatient();
  }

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
    return PatientMatch(nationalIdMatch: byId?.toPatient(), fileNoMatch: byFile?.toPatient(), nameMatches: [for (final p in byName) p.toPatient()]);
  }

  @override
  Future<Patient> create(NewPatient patient, {bool confirmFileNoDuplicate = false}) async {
    await _delay();
    final byId = patient.nationalId == null ? null : _patients.where((p) => p.nationalId == patient.nationalId).firstOrNull;
    if (byId != null) throw PatientConflict(PatientConflict.duplicate, byId.id);
    final fileNo = patient.fileNo == null ? null : normaliseIdentifier(patient.fileNo!);
    final byFile = fileNo == null ? null : _patients.where((p) => p.fileNo == fileNo).firstOrNull;
    if (byFile != null && !confirmFileNoDuplicate) throw PatientConflict(PatientConflict.fileNoExists, byFile.id);
    final row = _Row('p-${_next++}', patient.fullName, patient.nationalId, fileNo, 0, DateTime.now().toUtc());
    _patients.insert(0, row);
    return row.toPatient();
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
  _Row(this.id, this.name, this.nationalId, this.fileNo, this.consents, this.createdAt);

  final String id;
  final String name;
  final String? nationalId;
  final String? fileNo;
  final int consents;
  final DateTime createdAt;

  Patient toPatient() => Patient(
    id: id,
    fullName: name,
    nationalIdLast4: nationalId?.substring(nationalId!.length - 4),
    fileNo: fileNo,
    consentsCount: consents,
    createdAt: createdAt,
  );
}
