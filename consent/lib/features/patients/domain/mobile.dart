import 'patient_query.dart';

/// Saudi mobile numbers (docs/dental-consent-api.md §9.2). The API stores them as `+9665XXXXXXXX` and accepts
/// `05XXXXXXXX`, `5XXXXXXXX`, `9665…`, `+9665…` (and `009665…`), with Arabic-Indic digits.
abstract final class SaudiMobile {
  static final _separators = RegExp('[\\s\u00A0\u200E\u200F()\u2010-\u2015\u2212.-]');
  static final _forms = RegExp(r'^(?:\+966|00966|966|0)?(5\d{8})$');

  /// The nine digits after the country code (`5XXXXXXXX`), or null when [input] is not a Saudi mobile number.
  static String? _subscriber(String input) {
    final compact = latinDigits(input).replaceAll(_separators, '');
    return _forms.firstMatch(compact)?.group(1);
  }

  /// `+9665XXXXXXXX`, as the API stores it, or null when [input] is not a Saudi mobile number.
  static String? normalise(String input) {
    final s = _subscriber(input);
    return s == null ? null : '+966$s';
  }

  static bool isValid(String input) => _subscriber(input) != null;

  /// `05XXXXXXXX`: what the search sends as `q` and the reading returns.
  static String? local(String input) {
    final s = _subscriber(input);
    return s == null ? null : '0$s';
  }

  /// `050 000 0123`, for showing a number the user typed or the sheet gave; [input] as it is when it is not valid.
  static String display(String input) {
    final s = _subscriber(input);
    if (s == null) return input;
    final l = '0$s';
    return '${l.substring(0, 3)} ${l.substring(3, 6)} ${l.substring(6)}';
  }

  /// `05• ••• 4417`: the masked form the API returns and the screens show (the fixed `05• ••• ` and the last four).
  static String masked(String last4) => '05• ••• $last4';

  /// A search query that is a mobile number: `05…`, `9665…`, `+9665…` or `009665…` (a bare `5XXXXXXXX` stays a file
  /// number, as on the server).
  static bool isSearchable(String input) {
    final compact = latinDigits(input).replaceAll(_separators, '');
    return RegExp(r'^(?:\+966|00966|966|0)5\d{8}$').hasMatch(compact);
  }
}
