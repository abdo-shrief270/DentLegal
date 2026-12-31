/// Times come from the server in UTC and are shown in the clinic's time zone (`clinic.timezone`, contract §9.6),
/// whatever the device's own zone is.
///
/// The app has no time-zone database, so it knows the fixed offsets of the zones Saudi clinics and their neighbours
/// use; none of them observes daylight saving time. Any other IANA name falls back to Asia/Riyadh (+03:00).
// TODO(consent): use a time-zone database (the `timezone` package) if clinics outside these fixed-offset zones appear.
abstract final class ClinicTime {
  static const fallbackZone = 'Asia/Riyadh';

  static const _offsets = <String, Duration>{
    'Asia/Riyadh': Duration(hours: 3),
    'Asia/Kuwait': Duration(hours: 3),
    'Asia/Bahrain': Duration(hours: 3),
    'Asia/Qatar': Duration(hours: 3),
    'Asia/Aden': Duration(hours: 3),
    'Asia/Baghdad': Duration(hours: 3),
    'Asia/Amman': Duration(hours: 3),
    'Asia/Dubai': Duration(hours: 4),
    'Asia/Muscat': Duration(hours: 4),
    'UTC': Duration.zero,
    'Etc/UTC': Duration.zero,
  };

  /// The offset of [zone], or Riyadh's for a zone this build doesn't know.
  static Duration offsetOf(String? zone) => _offsets[zone] ?? _offsets[fallbackZone]!;

  /// [utc] as the wall-clock time in [zone]. The result is a UTC-flagged [DateTime] holding the local fields, so
  /// formatting it never applies the device's zone.
  static DateTime inZone(DateTime utc, String? zone) => utc.toUtc().add(offsetOf(zone));

  /// `2026-12-19  14:05` in [zone], with Western digits; `—` for no time.
  static String format(DateTime? utc, String? zone) {
    if (utc == null) return '—';
    final t = inZone(utc, zone);
    return '${_date(t)}  ${_two(t.hour)}:${_two(t.minute)}';
  }

  /// `2026-12-19` in [zone].
  static String date(DateTime? utc, String? zone) => utc == null ? '—' : _date(inZone(utc, zone));

  static String _date(DateTime t) => '${t.year.toString().padLeft(4, '0')}-${_two(t.month)}-${_two(t.day)}';

  static String _two(int v) => v.toString().padLeft(2, '0');

  /// `+03:00`, to say which zone a time is in.
  static String offsetLabel(String? zone) {
    final o = offsetOf(zone);
    final sign = o.isNegative ? '-' : '+';
    final m = o.inMinutes.abs();
    return '$sign${(m ~/ 60).toString().padLeft(2, '0')}:${(m % 60).toString().padLeft(2, '0')}';
  }
}
