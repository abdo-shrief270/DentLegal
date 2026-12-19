import 'dart:typed_data';

import '../domain/ocr_models.dart';

/// Fake mode (`MOCK_DATA`): every sheet "reads" as the same synthetic patient after [readTime]. The name is certain,
/// the national ID is uncertain (as a read that fails the checksum is), and the file number couldn't be read, so the
/// review screen's marks and gate are exercised. The boxes match `tool/gen_exam_sheet.py`'s demo sheet.
class FakeOcrRepository implements OcrRepository {
  FakeOcrRepository({this.latency = const Duration(milliseconds: 400), this.readTime = const Duration(milliseconds: 2500), DateTime Function()? now})
    : _now = now ?? DateTime.now;

  final Duration latency;
  final Duration readTime;
  final DateTime Function() _now;

  final Map<String, DateTime> _started = {};
  final Set<String> _confirmed = {};
  int _next = 1;

  /// The confirm calls received, for the tests: (job, patient, corrected fields).
  final List<(String, String, List<String>)> confirms = [];

  static const demoFields = {
    OcrField.fullName: OcrFieldValue(value: 'سلمى فهد العتيبي', confidence: 0.93, uncertain: false, box: NormBox(0.36, 0.215, 0.5, 0.07)),
    OcrField.nationalId: OcrFieldValue(value: '1098765431', confidence: 0.58, uncertain: true, box: NormBox(0.36, 0.315, 0.38, 0.07)),
    OcrField.fileNo: OcrFieldValue(value: null, confidence: 0, uncertain: true, box: NormBox(0.36, 0.415, 0.3, 0.07)),
  };

  @override
  Future<OcrJob> submit(Uint8List jpeg) async {
    await Future<void>.delayed(latency);
    final id = 'ocr-${(_next++).toString().padLeft(4, '0')}';
    _started[id] = _now();
    return OcrJob(id: id, status: OcrStatus.pending);
  }

  @override
  Future<OcrJob> get(String id) async {
    await Future<void>.delayed(latency ~/ 2);
    final started = _started[id];
    if (started == null) throw StateError('unknown job');
    if (_confirmed.contains(id)) return OcrJob(id: id, status: OcrStatus.confirmed);
    if (_now().difference(started) < readTime) return OcrJob(id: id, status: OcrStatus.processing);
    return OcrJob(id: id, status: OcrStatus.completed, imageWidth: 1800, imageHeight: 2400, fields: demoFields);
  }

  @override
  Future<void> confirm(String id, {required String patientId, required List<String> correctedFields}) async {
    await Future<void>.delayed(latency);
    confirms.add((id, patientId, correctedFields));
    _confirmed.add(id);
  }
}
