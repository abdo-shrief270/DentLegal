import 'dart:typed_data';

import 'package:dental_consent/features/ocr/data/fake_ocr_repository.dart';
import 'package:dental_consent/features/ocr/domain/ocr_models.dart';

/// An OCR repository whose answers a test sets: `submit` answers [submitAnswer] (an [OcrJob] or something to throw),
/// each `get` takes the next of [polls] (the last one repeats), `confirm` throws the next of [confirmErrors] if any.
class ScriptedOcr implements OcrRepository {
  ScriptedOcr({List<Object>? polls}) : polls = polls ?? [processing(), completed()];

  static const jobId = 'job-0001';

  static OcrJob processing([String id = jobId]) => OcrJob(id: id, status: OcrStatus.processing);
  static OcrJob completed([String id = jobId, Map<OcrField, OcrFieldValue> fields = FakeOcrRepository.demoFields]) =>
      OcrJob(id: id, status: OcrStatus.completed, imageWidth: 300, imageHeight: 400, fields: fields);
  static OcrJob failed(String code, [String id = jobId]) => OcrJob(id: id, status: OcrStatus.failed, errorCode: code);

  Object submitAnswer = OcrJob(id: jobId, status: OcrStatus.pending);
  final List<Object> polls;
  final List<Object> confirmErrors = [];

  final List<Uint8List> submitted = [];
  int gets = 0;
  final List<(String, String, List<String>)> confirms = [];

  @override
  Future<OcrJob> submit(Uint8List jpeg) async {
    submitted.add(jpeg);
    final a = submitAnswer;
    if (a is OcrJob) return a;
    throw a;
  }

  @override
  Future<OcrJob> get(String id) async {
    final a = polls.length > 1 ? polls.removeAt(0) : polls.single;
    gets++;
    if (a is OcrJob) return a;
    throw a;
  }

  @override
  Future<void> confirm(String id, {required String patientId, required List<String> correctedFields}) async {
    confirms.add((id, patientId, correctedFields));
    if (confirmErrors.isNotEmpty) throw confirmErrors.removeAt(0);
  }
}
