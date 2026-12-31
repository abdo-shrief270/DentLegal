import '../../cases/domain/case_models.dart';

enum PickSource { scanner, pdf, photo }

/// Photos imported from the photo library in one go («استيراد من الاستوديو»).
const maxPhotosPerPick = 10;

/// The API refuses a case's (or stage's) 16th file (`too_many_files`), so the app stops before uploading it.
const maxDocumentsPerCase = 15;

/// Gets documents from the device: `scanner` one photo from the camera (the native document scanner, VisionKit /
/// ML Kit, later), `pdf` one PDF from the file picker, `photo` up to [max] photos from the photo library (the images
/// file chooser on the web), each its own document.
/// The fake picker returns sample documents; the real one reads the files through the native plugins (plan §6.5).
abstract interface class DocumentPicker {
  Future<PickResult> pick(PickSource source, {int max = maxPhotosPerPick});
}

enum PickFailureReason {
  tooLarge('الحجم أكبر من 20 م.ب'),
  unsupported('الصيغة غير مدعومة، اختر JPG أو PNG');

  const PickFailureReason(this.label);
  final String label;
}

/// A picked file that cannot be attached; the others in the same pick still are.
class PickFailure {
  const PickFailure(this.name, this.reason);
  final String name;
  final PickFailureReason reason;

  @override
  bool operator ==(Object other) => other is PickFailure && other.name == name && other.reason == reason;

  @override
  int get hashCode => Object.hash(name, reason);

  @override
  String toString() => '$name: ${reason.label}';
}

/// What one pick gave: the documents to attach, the files refused, and how many were left out over the limit.
/// Nothing at all means the dentist cancelled.
class PickResult {
  const PickResult({this.documents = const [], this.failures = const [], this.skipped = 0});
  const PickResult.cancelled() : this();
  PickResult.single(CaseDocument doc) : this(documents: [doc]);

  final List<CaseDocument> documents;
  final List<PickFailure> failures;

  /// Files picked beyond the limit, not attached.
  final int skipped;

  bool get isEmpty => documents.isEmpty && failures.isEmpty && skipped == 0;

  /// What to tell the dentist, or null when there is nothing to say (one file attached, or a cancel). [limit] is the
  /// most this pick could attach: below [maxPhotosPerPick] it was the case's file limit that cut it short.
  /// «تم إرفاق 3 صور، وتعذّر إرفاق صورة واحدة: الحجم أكبر من 20 م.ب.»
  String? summary({required bool photos, int limit = maxPhotosPerPick}) {
    if (isEmpty || (documents.length == 1 && failures.isEmpty && skipped == 0)) return null;
    String count(int n) => photos ? photoCount(n) : fileCount(n);
    final parts = <String>[];
    if (documents.isNotEmpty) parts.add('تم إرفاق ${count(documents.length)}');
    if (failures.isNotEmpty) {
      final reasons = {for (final f in failures) f.reason.label}.join('، ');
      final what = !photos && failures.length == 1 && documents.isEmpty ? 'الملف' : count(failures.length);
      parts.add('${documents.isEmpty ? '' : 'و'}تعذّر إرفاق $what: $reasons');
    }
    final sentence = parts.isEmpty ? '' : '${parts.join('، ')}.';
    if (skipped == 0) return sentence;
    final over = limit < maxPhotosPerPick
        ? 'الحد الأقصى $maxDocumentsPerCase مستندًا لكل قضية، فلم يُرفق $skipped منها.'
        : 'يمكن إرفاق ${count(limit)} في كل مرة، فلم يُرفق $skipped منها.';
    return sentence.isEmpty ? over : '$sentence $over';
  }

  /// «صورة واحدة»، «صورتين»، «3 صور»، «11 صورة».
  static String photoCount(int n) => _count(n, 'صورة واحدة', 'صورتين', 'صور', 'صورة');

  static String fileCount(int n) => _count(n, 'ملف واحد', 'ملفين', 'ملفات', 'ملفًا');

  static String _count(int n, String one, String two, String few, String many) => switch (n) {
    1 => one,
    2 => two,
    >= 3 && <= 10 => '$n $few',
    _ => '$n $many',
  };
}
