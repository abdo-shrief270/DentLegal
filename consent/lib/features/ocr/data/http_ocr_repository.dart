import 'dart:typed_data';

import 'package:dio/dio.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/api_error.dart';

import '../domain/ocr_models.dart';

/// docs/dental-consent-api.md §7. The clinic and doctor headers are added centrally by the API client.
class HttpOcrRepository implements OcrRepository {
  const HttpOcrRepository(this._api);

  final ApiClient _api;

  static String _job(String id) => '/dc/ocr/jobs/${Uri.encodeComponent(id)}';

  @override
  Future<OcrJob> submit(Uint8List jpeg) async {
    final form = FormData.fromMap({'image': MultipartFile.fromBytes(jpeg, filename: 'exam-sheet.jpg', contentType: DioMediaType('image', 'jpeg'))});
    try {
      return OcrJob.fromJson(await _api.post<Json>('/dc/ocr/jobs', body: form));
    } on ApiError catch (e) {
      if (e.status == 422 && e.code == 'ocr_image_invalid') throw OcrImageInvalid(e.details['reason'] as String?);
      rethrow;
    }
  }

  @override
  Future<OcrJob> get(String id) async => OcrJob.fromJson(await _api.get<Json>(_job(id)));

  @override
  Future<void> confirm(String id, {required String patientId, required List<String> correctedFields}) async {
    try {
      await _api.post<Object?>('${_job(id)}/confirm', body: {'patient_id': patientId, 'corrected_fields': correctedFields});
    } on ApiError catch (e) {
      if (e.status == 409 && e.code == 'ocr_job_confirmed') return;
      rethrow;
    }
  }
}
