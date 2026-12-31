import 'package:dental_consent/features/patients/data/fake_patient_repository.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';

/// A patient repository whose answers a test sets: each `create` takes the next answer (a [Patient] or something to
/// throw), and `search` answers [searchAnswer] after [searchDelay]. `get` and anything unset fall back to the fake.
class ScriptedPatients implements PatientRepository {
  final _fake = FakePatientRepository(latency: Duration.zero);

  PatientMatch? matchAnswer;
  final List<Object> createAnswers = [];
  final List<(NewPatient, bool)> creates = [];
  Object? searchAnswer;
  Duration searchDelay = Duration.zero;
  final List<String> searches = [];

  /// The `age` of each search, in order.
  final List<int?> searchAges = [];

  @override
  Future<List<Patient>> search(String query, {int? age}) async {
    searches.add(query);
    searchAges.add(age);
    if (searchDelay > Duration.zero) await Future<void>.delayed(searchDelay);
    final a = searchAnswer;
    if (a == null) return _fake.search(query, age: age);
    if (a is List<Patient>) return a;
    throw a;
  }

  @override
  Future<Patient> get(String id) => _fake.get(id);

  @override
  Future<List<ExamSheet>> examSheets(String patientId) => _fake.examSheets(patientId);

  @override
  Future<PatientMatch> match(NewPatient patient) async => matchAnswer ?? await _fake.match(patient);

  @override
  Future<Patient> create(NewPatient patient, {bool confirmFileNoDuplicate = false}) async {
    creates.add((patient, confirmFileNoDuplicate));
    if (createAnswers.isEmpty) return _fake.create(patient, confirmFileNoDuplicate: confirmFileNoDuplicate);
    final a = createAnswers.removeAt(0);
    if (a is Patient) return a;
    throw a;
  }
}
