import 'package:dental_consent/features/patients/domain/mobile.dart';
import 'package:dental_consent/features/patients/domain/patient_query.dart';
import 'package:flutter_test/flutter_test.dart';

/// Saudi mobile numbers (docs/dental-consent-api.md §9.2): every accepted form normalises to `+9665XXXXXXXX`.
void main() {
  test('every accepted form normalises to +9665XXXXXXXX', () {
    for (final input in [
      '0500000123',
      '500000123',
      '966500000123',
      '+966500000123',
      '00966500000123',
      '050 000 0123',
      '050-000-0123',
      '+966 50 000 0123',
      '(050) 000 0123',
      '٠٥٠٠٠٠٠١٢٣',
      '۰۵۰۰۰۰۰۱۲۳',
      ' 0500000123 ',
    ]) {
      expect(SaudiMobile.normalise(input), '+966500000123', reason: input);
      expect(SaudiMobile.isValid(input), isTrue, reason: input);
    }
  });

  test('anything else is not a Saudi mobile', () {
    for (final input in ['', '05000001', '05000001234', '0400000123', '1012345678', '+971500000123', '0500O00123', '966400000123', '+9665000001234']) {
      expect(SaudiMobile.normalise(input), isNull, reason: input);
      expect(SaudiMobile.isValid(input), isFalse, reason: input);
    }
  });

  test('local form, display form and the masked form', () {
    expect(SaudiMobile.local('+966500000123'), '0500000123');
    expect(SaudiMobile.display('٩٦٦٥٠٠٠٠٠١٢٣'), '050 000 0123');
    expect(SaudiMobile.display('0500'), '0500', reason: 'an invalid number is shown as typed');
    expect(SaudiMobile.masked('4417'), '05• ••• 4417');
  });

  test('search: 05…, 9665…, +9665… are mobiles; a bare 5XXXXXXXX stays a file number; national IDs are untouched', () {
    for (final input in ['0500000123', '٠٥٠٠٠٠٠١٢٣', '966500000123', '+966500000123', '050 000 0123']) {
      final q = PatientQuery.parse(input);
      expect(q.type, PatientQueryType.mobile, reason: input);
      expect(q.value, '0500000123', reason: input);
      expect(q.searchable, isTrue);
    }
    expect(PatientQuery.parse('500000123').type, PatientQueryType.fileNo);
    expect(PatientQuery.parse('1012345678').type, PatientQueryType.nationalId);
    expect(PatientQuery.parse('0400000123').type, isNot(PatientQueryType.mobile));
  });
}
