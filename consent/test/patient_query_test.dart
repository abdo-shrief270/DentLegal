import 'package:dental_consent/features/patients/domain/patient_query.dart';
import 'package:flutter_test/flutter_test.dart';

/// The one search field's input detection (national ID, file number, name words), with Arabic-Indic digits.
void main() {
  PatientQuery q(String s) => PatientQuery.parse(s);

  test('Arabic-Indic and Eastern Arabic-Indic digits become Latin', () {
    expect(latinDigits('١٠١٢٣٤٥٦٧٨'), '1012345678');
    expect(latinDigits('۲۰۳۶۷۸۹۰۱۲'), '2036789012');
    expect(latinDigits('F-٢٠٩٣١'), 'F-20931');
    expect(latinDigits('محمد'), 'محمد');
  });

  test('10 digits is a national ID, in any digits and with spaces', () {
    expect(q('1012345678'), isA<PatientQuery>().having((p) => p.type, 'type', PatientQueryType.nationalId).having((p) => p.value, 'value', '1012345678'));
    expect(q(' ١٠١٢٣٤٥٦٧٨ ').value, '1012345678');
    expect(q('١٠١٢٣٤٥٦٧٨').type, PatientQueryType.nationalId);
    expect(q('101 234 5678').type, PatientQueryType.nationalId);
    expect(q('۱۰۱۲۳۴۵۶۷۸').value, '1012345678');
  });

  test('a file-number pattern is a file number, upper-cased', () {
    for (final (input, value) in [
      ('F-20931', 'F-20931'),
      ('f-20931', 'F-20931'),
      ('MRN20931', 'MRN20931'),
      ('2024/551', '2024/551'),
      ('20931', '20931'),
      ('F-٢٠٩٣١', 'F-20931'),
      ('10123456789', '10123456789'),
    ]) {
      expect(q(input).type, PatientQueryType.fileNo, reason: input);
      expect(q(input).value, value, reason: input);
    }
  });

  test('anything else is name words; words under 3 letters are dropped', () {
    expect(q('محمد القحطاني'), isA<PatientQuery>().having((p) => p.type, 'type', PatientQueryType.name).having((p) => p.value, 'value', 'محمد القحطاني'));
    expect(q('سعد بن  فهد').value, 'سعد فهد');
    expect(q('Sarah Al-Harbi').type, PatientQueryType.name);
    expect(q('F 20931').type, PatientQueryType.tooShort);
  });

  test('empty and too-short input is not searched', () {
    expect(q('').type, PatientQueryType.empty);
    expect(q('   ').searchable, isFalse);
    expect(q('مح').type, PatientQueryType.tooShort);
    expect(q('بن آل').searchable, isFalse);
    expect(q('محمد').searchable, isTrue);
  });

  test('national ID validation: 10 digits starting with 1 or 2, Arabic-Indic accepted, no checksum', () {
    expect(isValidNationalId(normaliseNationalId('1012345678')), isTrue);
    expect(isValidNationalId(normaliseNationalId('٢٠٣٦٧٨٩٠١٢')), isTrue);
    expect(isValidNationalId(normaliseNationalId('1234567890')), isTrue, reason: 'the checksum is not enforced');
    expect(isValidNationalId(normaliseNationalId('3012345678')), isFalse);
    expect(isValidNationalId(normaliseNationalId('101234567')), isFalse);
    expect(isValidNationalId(normaliseNationalId('10123456789')), isFalse);
    expect(normaliseNationalId('  '), isNull);
  });
}
