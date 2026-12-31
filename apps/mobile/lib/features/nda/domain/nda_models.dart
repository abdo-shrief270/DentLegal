import 'package:dl_core/utils/dates.dart';

/// One published version of «اتفاقية عدم الإفصاح» (`GET /nda` → `current`). [sha256] is echoed back on acceptance
/// so the dentist accepts exactly the text shown.
class NdaDocument {
  const NdaDocument({required this.id, required this.version, required this.title, required this.bodyAr, required this.sha256, this.bodyEn, this.publishedAt});

  factory NdaDocument.fromJson(Map<String, dynamic> j) => NdaDocument(
    id: j['id'] as String,
    version: (j['version'] as num).toInt(),
    title: j['title'] as String? ?? '',
    bodyAr: j['body_ar'] as String? ?? '',
    bodyEn: j['body_en'] as String?,
    sha256: j['content_sha256'] as String? ?? '',
    publishedAt: j['published_at'] is String ? DateTime.parse(j['published_at'] as String) : null,
  );

  final String id;
  final int version;
  final String title;
  final String bodyAr;
  final String? bodyEn;
  final String sha256;
  final DateTime? publishedAt;
}

/// A recorded acceptance: the server's time (UTC), never the phone's.
class NdaAcceptance {
  const NdaAcceptance({required this.version, required this.acceptedAt});

  factory NdaAcceptance.fromJson(Map<String, dynamic> j) =>
      NdaAcceptance(version: (j['version'] as num).toInt(), acceptedAt: DateTime.parse(j['accepted_at'] as String).toUtc());

  final int version;
  final DateTime acceptedAt;

  /// «26 ديسمبر 2026 · … هـ، الساعة 5:42 م بتوقيت الرياض»
  String get acceptedAtLabel => NdaTime.riyadh(acceptedAt);
}

/// `GET /nda`: the current version (null while none is published), whether this dentist accepted it, and their latest
/// acceptance (possibly of an earlier version).
class NdaStatus {
  const NdaStatus({required this.required, this.current, this.acceptance});

  factory NdaStatus.fromJson(Map<String, dynamic> j) => NdaStatus(
    required: j['required'] as bool? ?? false,
    current: j['current'] is Map ? NdaDocument.fromJson((j['current'] as Map).cast<String, dynamic>()) : null,
    acceptance: j['acceptance'] is Map ? NdaAcceptance.fromJson((j['acceptance'] as Map).cast<String, dynamic>()) : null,
  );

  final bool required;
  final NdaDocument? current;
  final NdaAcceptance? acceptance;

  bool get acceptedCurrent => current != null && acceptance?.version == current!.version;
}

/// Times shown in Asia/Riyadh (UTC+3 all year, no daylight saving), whatever the phone's zone.
abstract final class NdaTime {
  static DateTime toRiyadh(DateTime utc) {
    final r = utc.toUtc().add(const Duration(hours: 3));
    // A plain (non-UTC) DateTime holding the wall-clock time in Riyadh, for AppDates.
    return DateTime(r.year, r.month, r.day, r.hour, r.minute, r.second);
  }

  static String riyadh(DateTime utc) {
    final local = toRiyadh(utc);
    return '${AppDates.both(local)}، الساعة ${AppDates.time(local)} بتوقيت الرياض';
  }
}
