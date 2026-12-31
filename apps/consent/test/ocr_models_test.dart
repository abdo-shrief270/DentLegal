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

    test('all five fields: mobile compared normalised, age as a number', () {
      const five = {...read, OcrField.mobile: OcrFieldValue(value: '0500000123', uncertain: false), OcrField.age: OcrFieldValue(value: '34', uncertain: false)};
      const same = NewPatient(fullName: 'سلمى فهد العتيبي', nationalId: '1098765431', mobile: '+966500000123', age: 34);
      expect(correctedFields(five, same), isEmpty, reason: '+966500000123 is the 0500000123 that was read');
      expect(correctedFields(five, same.copyWith(mobile: '+966500000124', age: 35, fileNo: 'F-1')), ['mobile', 'age', 'medical_file_no']);
      expect(correctedFields(five, same.copyWith(age: null)), ['age'], reason: 'a removed age is a correction');
      // Unread mobile and age typed in are corrections too.
      expect(correctedFields(read, same), ['mobile', 'age']);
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
        'mobile': {'value': '0500000123', 'confidence': 0.9, 'uncertain': false, 'box': null},
        'age': {'value': 34, 'confidence': 0.8, 'uncertain': false, 'box': null},
        'medical_file_no': {'value': null, 'confidence': 0.0, 'uncertain': true, 'box': null},
      },
      'error_code': null,
      'created_at': '2026-12-19T10:00:00Z',
    });
    expect(job.status, OcrStatus.completed);
    expect((job.imageWidth, job.imageHeight), (2400, 1800));
    expect(job.fields![OcrField.fullName]!.box, const NormBox(0.12, 0.2, 0.4, 0.05));
    expect(job.fields![OcrField.nationalId]!.box, isNull);
    expect(job.fields![OcrField.age]!.value, '34', reason: 'age comes as an integer');
    expect(job.initialValues, const NewPatient(fullName: 'سلمى فهد العتيبي', nationalId: '1098765431', mobile: '0500000123', age: 34));
    // "Uncertain read" and "not read" are told apart.
    expect(job.uncertainFields, {PatientField.nationalId});
    expect(job.unreadFields, {PatientField.fileNo});
    expect(OcrJob.fromJson({'id': 'x', 'status': 'later'}).status, OcrStatus.unknown);
    expect(OcrJob.fromJson({'id': 'x', 'status': 'failed', 'error_code': 'docgen_unavailable'}).errorCode, OcrJob.docgenUnavailable);
  });

  test('an empty value is "not read", never "uncertain"; values never appear in toString', () {
    expect(const OcrFieldValue(value: '  ', uncertain: false).needsReview, isTrue);
    expect(const OcrFieldValue(value: '  ', uncertain: false).unread, isTrue);
    expect(const OcrFieldValue(uncertain: true).uncertainRead, isFalse);
    expect(const OcrFieldValue(value: '1', uncertain: true).uncertainRead, isTrue);
    // A job missing a field (an older reader) treats it as not read.
    expect(OcrJob.fromJson({'id': 'x', 'status': 'completed', 'fields': <String, Object>{}}).unreadFields, PatientField.values.toSet());
    expect(FakeOcrRepository.demoFields[OcrField.fullName].toString(), isNot(contains('سلمى')));
    expect(const IdentityResult(patientId: 'p-1', ocrJobId: 'j', identitySource: IdentitySource.ocr).toJson(), {
      'patient_id': 'p-1',
      'ocr_job_id': 'j',
      'identity_source': 'ocr',
    });
  });

  test('the fake reading has all five fields: three certain, one uncertain and one unread, each with a box', () {
    final f = FakeOcrRepository.demoFields;
    expect(f.keys.toSet(), OcrField.values.toSet());
    expect(f.values.where((v) => !v.needsReview), hasLength(3));
    expect(f[OcrField.nationalId]!.uncertainRead, isTrue);
    expect(f[OcrField.fileNo]!.unread, isTrue);
    expect(f.values.every((v) => v.box != null), isTrue);
  });
}
