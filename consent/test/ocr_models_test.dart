import 'package:dental_consent/features/ocr/data/fake_ocr_repository.dart';
import 'package:dental_consent/features/ocr/domain/ocr_models.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/patients/presentation/widgets/patient_identity_form.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const read = {
    OcrField.fullName: OcrFieldValue(value: 'سلمى فهد العتيبي', confidence: 0.93, uncertain: false),
    OcrField.nationalId: OcrFieldValue(value: '1098765431', confidence: 0.58, uncertain: true),
    OcrField.fileNo: OcrFieldValue(value: null, confidence: 0, uncertain: true),
  };

  group('corrected_fields', () {
    test('nothing changed (and an unread field left empty) → none', () {
      expect(correctedFields(read, const NewPatient(fullName: 'سلمى فهد العتيبي', nationalId: '1098765431')), isEmpty);
    });

    test('formatting differences are not corrections: spaces in the name, Arabic-Indic digits, dashes and case', () {
      final fileRead = {...read, OcrField.fileNo: const OcrFieldValue(value: 'f-30117', uncertain: false)};
      expect(correctedFields(fileRead, const NewPatient(fullName: ' سلمى  فهد العتيبي ', nationalId: '١٠٩٨٧٦٥٤٣١', fileNo: 'F30117')), isEmpty);
    });

    test('an edited ID, a filled-in file number and a removed value are corrections, in the API keys', () {
      expect(correctedFields(read, const NewPatient(fullName: 'سلمى فهد العتيبي', nationalId: '1098765432', fileNo: 'F-30117')), [
        'national_id',
        'medical_file_no',
      ]);
      expect(correctedFields(read, const NewPatient(fullName: 'سلمى العتيبي')), ['full_name', 'national_id']);
    });

    test('no fields at all: every value given counts as corrected', () {
      expect(correctedFields(null, const NewPatient(fullName: 'سلمى', fileNo: 'A1')), ['full_name', 'medical_file_no']);
    });
  });

  test('OcrJob.fromJson per the contract, and what the review marks', () {
    final job = OcrJob.fromJson({
      'id': 'uuid-1',
      'status': 'completed',
      'image': {'width': 2400, 'height': 1800},
      'fields': {
        'full_name': {
          'value': 'سلمى فهد العتيبي',
          'confidence': 0.91,
          'uncertain': false,
          'box': {'x': 0.12, 'y': 0.2, 'w': 0.4, 'h': 0.05},
        },
        'national_id': {'value': '1098765431', 'confidence': 0.62, 'uncertain': true, 'box': null},
        'medical_file_no': {'value': null, 'confidence': 0.0, 'uncertain': true, 'box': null},
      },
      'error_code': null,
      'created_at': '2026-12-19T10:00:00Z',
    });
    expect(job.status, OcrStatus.completed);
    expect((job.imageWidth, job.imageHeight), (2400, 1800));
    expect(job.fields![OcrField.fullName]!.box, const NormBox(0.12, 0.2, 0.4, 0.05));
    expect(job.fields![OcrField.nationalId]!.box, isNull);
    expect(job.initialValues, const NewPatient(fullName: 'سلمى فهد العتيبي', nationalId: '1098765431'));
    expect(job.fieldsToReview, {PatientField.nationalId, PatientField.fileNo});
    expect(OcrJob.fromJson({'id': 'x', 'status': 'later'}).status, OcrStatus.unknown);
    expect(OcrJob.fromJson({'id': 'x', 'status': 'failed', 'error_code': 'docgen_unavailable'}).errorCode, OcrJob.docgenUnavailable);
  });

  test('a certain field with an empty value still needs review; values never appear in toString', () {
    expect(const OcrFieldValue(value: '  ', uncertain: false).needsReview, isTrue);
    expect(FakeOcrRepository.demoFields[OcrField.fullName].toString(), isNot(contains('سلمى')));
    expect(const IdentityResult(patientId: 'p-1', ocrJobId: 'j', identitySource: IdentitySource.ocr).toJson(), {
      'patient_id': 'p-1',
      'ocr_job_id': 'j',
      'identity_source': 'ocr',
    });
  });

  test('the fake reading has one certain, one uncertain and one unread field, each with a box', () {
    final f = FakeOcrRepository.demoFields;
    expect(f.values.where((v) => !v.needsReview), hasLength(1));
    expect(f[OcrField.nationalId]!.uncertain, isTrue);
    expect(f[OcrField.fileNo]!.value, isNull);
    expect(f.values.every((v) => v.box != null), isTrue);
  });
}
