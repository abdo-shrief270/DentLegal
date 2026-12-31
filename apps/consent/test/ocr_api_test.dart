import 'dart:typed_data';

import 'package:dental_consent/features/ocr/data/http_ocr_repository.dart';
import 'package:dental_consent/features/ocr/domain/ocr_models.dart';
import 'package:dio/dio.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter_test/flutter_test.dart';

import 'support/fake_adapter.dart';

/// The OCR HTTP repository against the JSON of docs/dental-consent-api.md §7 (examples follow
/// apps/api/tests/Feature/Consent/OcrJobTest.php). Synthetic data.
void main() {
  late FakeAdapter adapter;
  const id = '0193f6a2-7c1e-7000-8000-0000000000aa';
  const patientId = '0193f6a2-7c1e-7000-8000-000000000001';

  HttpOcrRepository repo(Map<String, Object Function(RequestOptions r)> routes) {
    adapter = FakeAdapter(routes);
    final api = ApiClient(tokens: MemoryTokenStore(), baseUrl: 'http://api.test');
    api.dio.httpClientAdapter = adapter;
    return HttpOcrRepository(api);
  }

  Map<String, Object?> apiError(String code, {Map<String, Object?> details = const {}}) => {
    'error': {'code': code, 'message': 'رسالة', 'details': details},
  };

  Map<String, Object?> jobJson(String status, {Object? fields, String? error}) => {
    'data': {
      'id': id,
      'status': status,
      'image': {'width': 1200, 'height': 900},
      'fields': fields,
      'error_code': error,
      'created_at': '2026-12-19T09:00:00Z',
    },
  };

  test('submit: multipart image (JPEG) to POST /dc/ocr/jobs; 202 maps the job', () async {
    final r = repo({'POST /dc/ocr/jobs': (_) => FakeAdapter.status(202, jobJson('pending'))});
    final jpeg = Uint8List.fromList([0xFF, 0xD8, 0xFF, 0xE0, 1, 2, 3, 0xFF, 0xD9]);
    final job = await r.submit(jpeg);
    expect(job.id, id);
    expect(job.status, OcrStatus.pending);
    expect(job.fields, isNull);
    final form = adapter.sent.single.data as FormData;
    expect(form.files.single.key, 'image');
    expect(form.files.single.value.filename, 'exam-sheet.jpg');
    expect(form.files.single.value.contentType.toString(), 'image/jpeg');
    expect(form.files.single.value.length, jpeg.length);
  });

  test('submit: 422 ocr_image_invalid becomes OcrImageInvalid with the reason; other errors pass through', () async {
    final r = repo({
      'POST /dc/ocr/jobs': (_) => FakeAdapter.status(422, apiError('ocr_image_invalid', details: {'reason': 'too_large'})),
    });
    await expectLater(r.submit(Uint8List(4)), throwsA(isA<OcrImageInvalid>().having((e) => e.reason, 'reason', 'too_large')));
    final r2 = repo({'POST /dc/ocr/jobs': (_) => FakeAdapter.status(403, apiError('grant_required'))});
    await expectLater(r2.submit(Uint8List(4)), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'grant_required')));
  });

  test('get: a completed job maps the three fields with values, flags and boxes', () async {
    final r = repo({
      'GET /dc/ocr/jobs/$id': (_) => jobJson(
        'completed',
        fields: {
          'full_name': {
            'value': 'سلمى فهد العتيبي',
            'confidence': 0.91,
            'uncertain': false,
            'box': {'x': 0.12, 'y': 0.2, 'w': 0.4, 'h': 0.05},
          },
          'national_id': {
            'value': '1098765431',
            'confidence': 0.62,
            'uncertain': true,
            'box': {'x': 0.12, 'y': 0.3, 'w': 0.3, 'h': 0.05},
          },
          'medical_file_no': {'value': null, 'confidence': 0.0, 'uncertain': true, 'box': null},
        },
      ),
    });
    final job = await r.get(id);
    expect(job.status, OcrStatus.completed);
    expect((job.imageWidth, job.imageHeight), (1200, 900));
    expect(job.fields![OcrField.fullName]!.value, 'سلمى فهد العتيبي');
    expect(job.fields![OcrField.fullName]!.uncertain, isFalse);
    expect(job.fields![OcrField.nationalId]!.confidence, 0.62);
    expect(job.fields![OcrField.nationalId]!.box, const NormBox(0.12, 0.3, 0.3, 0.05));
    expect(job.fields![OcrField.fileNo]!.value, isNull);
    expect(job.fields![OcrField.fileNo]!.needsReview, isTrue);
  });

  test('get: failed and expired jobs carry no fields; error_code is kept', () async {
    final r = repo({'GET /dc/ocr/jobs/$id': (_) => jobJson('failed', error: 'docgen_unavailable')});
    final job = await r.get(id);
    expect(job.status, OcrStatus.failed);
    expect(job.errorCode, OcrJob.docgenUnavailable);
    expect(job.fields, isNull);
  });

  test('confirm: POST /dc/ocr/jobs/{id}/confirm with patient_id and corrected_fields; 204', () async {
    final r = repo({'POST /dc/ocr/jobs/$id/confirm': (_) => FakeAdapter.status(204, null)});
    await r.confirm(id, patientId: patientId, correctedFields: ['national_id', 'medical_file_no']);
    expect(adapter.bodies('POST', '/confirm').single, {
      'patient_id': patientId,
      'corrected_fields': ['national_id', 'medical_file_no'],
    });
    await r.confirm(id, patientId: patientId, correctedFields: const []);
    expect(adapter.bodies('POST', '/confirm').last, {'patient_id': patientId, 'corrected_fields': <String>[]});
  });

  test('confirm: a second confirm (409 ocr_job_confirmed) counts as done; not ready (409) and 404 are errors', () async {
    final r = repo({'POST /dc/ocr/jobs/$id/confirm': (_) => FakeAdapter.status(409, apiError('ocr_job_confirmed'))});
    await r.confirm(id, patientId: patientId, correctedFields: const []);
    final r2 = repo({
      'POST /dc/ocr/jobs/$id/confirm': (_) => FakeAdapter.status(409, apiError('ocr_job_not_ready', details: {'status': 'processing'})),
    });
    await expectLater(r2.confirm(id, patientId: patientId, correctedFields: const []), throwsA(isA<ApiError>()));
    final r3 = repo({'POST /dc/ocr/jobs/$id/confirm': (_) => FakeAdapter.status(404, apiError('not_found'))});
    await expectLater(r3.confirm(id, patientId: patientId, correctedFields: const []), throwsA(isA<ApiError>().having((e) => e.status, 'status', 404)));
  });
}
