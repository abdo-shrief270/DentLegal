import 'mobile.dart';

/// Turns Arabic-Indic (٠١٢٣٤٥٦٧٨٩) and Eastern Arabic-Indic (۰۱۲۳۴۵۶۷۸۹) digits into Latin ones; everything else is
/// kept as it is.
String latinDigits(String input) {
  final out = StringBuffer();
  for (final rune in input.runes) {
    if (rune >= 0x0660 && rune <= 0x0669) {
      out.writeCharCode(0x30 + rune - 0x0660);
    } else if (rune >= 0x06F0 && rune <= 0x06F9) {
      out.writeCharCode(0x30 + rune - 0x06F0);
    } else {
      out.writeCharCode(rune);
    }
  }
  return out.toString();
}

/// A Saudi national ID or iqama number as the API accepts it: exactly 10 digits starting with 1 or 2. The checksum is
/// deliberately not checked (docs/dental-consent-api.md §4).
final nationalIdPattern = RegExp(r'^[12]\d{9}$');

/// [input] with Latin digits and no spaces, or null when it is empty.
String? normaliseNationalId(String input) {
  final digits = latinDigits(input).replaceAll(RegExp(r'\s'), '');
  return digits.isEmpty ? null : digits;
}

bool isValidNationalId(String? digits) => digits != null && nationalIdPattern.hasMatch(digits);

/// An identifier as the API stores and compares it (`BlindIndex::normaliseIdentifier`): Latin digits, no spaces,
/// dashes or tatweel, upper case. «F-٢٠٩٣١» and `f20931` are the same file number, `F20931`.
String normaliseIdentifier(String input) => latinDigits(input).replaceAll(RegExp('[\\s\u2010-\u2015\u2212\u0640-]', unicode: true), '').toUpperCase();

/// A file number the API accepts once normalised: letters, digits, `/`, `.`, `_` and `#`, up to 40 characters.
bool isValidFileNo(String input) {
  final n = normaliseIdentifier(input);
  return n.isNotEmpty && n.length <= 40 && RegExp(r'^[\p{L}\p{N}/._#]+$', unicode: true).hasMatch(n);
}

/// What the one search field holds.
enum PatientQueryType {
  /// Nothing typed yet.
  empty,

  /// A Saudi mobile number (`05…`, `9665…`, `+9665…`): matched exactly; sent as `05XXXXXXXX` (§9.2, tier 0).
  mobile,

  /// 10 digits: matched exactly against the national ID.
  nationalId,

  /// A file number such as `F-20931`, `MRN20931`, `2024/551` or `20931`: matched exactly.
  fileNo,

  /// Name words; each word of 3 letters or more is matched by prefix, and all of them must match.
  name,

  /// Name words, but none has 3 letters yet: nothing is searched.
  tooShort,
}

/// The search field's text, classified and normalised into the `q` sent to `GET /dc/patients/search`.
class PatientQuery {
  const PatientQuery._(this.type, this.value);

  factory PatientQuery.parse(String input) {
    final text = latinDigits(input).trim().replaceAll(RegExp(r'\s+'), ' ');
    if (text.isEmpty) return const PatientQuery._(PatientQueryType.empty, '');

    final compact = text.replaceAll(' ', '');
    if (SaudiMobile.isSearchable(text)) return PatientQuery._(PatientQueryType.mobile, SaudiMobile.local(text)!);
    if (RegExp(r'^\d{10}$').hasMatch(compact)) return PatientQuery._(PatientQueryType.nationalId, compact);
    if (_fileNo.hasMatch(text)) return PatientQuery._(PatientQueryType.fileNo, text.toUpperCase());

    // Single letters and two-letter particles («بن», «آل», "al") are not searchable on their own.
    final words = text.split(' ').where((w) => _letters(w) >= minNameWordLength).toList();
    if (words.isEmpty) return PatientQuery._(PatientQueryType.tooShort, text);
    return PatientQuery._(PatientQueryType.name, words.join(' '));
  }

  static const minNameWordLength = 3;

  /// Up to six Latin letters, an optional `-` or `/`, then digits (with `-` or `/` groups): no spaces.
  static final _fileNo = RegExp(r'^[A-Za-z]{0,6}[-/]?\d+(?:[-/]\d+)*$');

  static int _letters(String word) => RegExp(r'[\p{L}]', unicode: true).allMatches(word).length;

  final PatientQueryType type;

  /// What is sent as `q`.
  final String value;

  bool get searchable =>
      type == PatientQueryType.mobile || type == PatientQueryType.nationalId || type == PatientQueryType.fileNo || type == PatientQueryType.name;

  @override
  bool operator ==(Object other) => other is PatientQuery && other.type == type && other.value == value;

  @override
  int get hashCode => Object.hash(type, value);

  @override
  String toString() => 'PatientQuery($type, $value)';
}
