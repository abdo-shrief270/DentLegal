import 'package:freezed_annotation/freezed_annotation.dart';

import '../../consents/domain/consent_models.dart';

part 'customization_models.freezed.dart';

/// Customisation of a draft consent (docs/dental-consent-api.md §10, plan §6.4): the doctor's changes to the composed
/// text, saved as numbered revisions of the record. The template versions are never written to.

/// `mode` of a revision: A (additional text: `add_block` and `append` on template blocks), B (advanced edits), C (the
/// version saved for this patient; a reset is stored with it too). Revision 1 is the composed text; anything this
/// build does not know is [other].
enum CustomizationMode {
  additionalText('additional_text'),
  advanced('advanced'),
  savedVersion('saved_version'),
  composed('composed'),
  other('other');

  const CustomizationMode(this.code);

  final String code;

  static CustomizationMode parse(String? v) => values.firstWhere((m) => m.code == v, orElse: () => other);
}

/// The two languages of every block.
enum BlockLanguage {
  ar,
  en;

  static BlockLanguage? parse(String? v) => switch (v) {
    'ar' => ar,
    'en' => en,
    _ => null,
  };
}

/// One operation of `POST /dc/consents/{id}/customizations` (§10 `Change`).
sealed class ContentChange {
  const ContentChange({this.reason});

  /// Why the doctor made the change; required to remove a `deletion_restricted` block.
  final String? reason;

  /// The block the change is about: the block it changes, or the one a new block goes after.
  String get targetKey;

  String get op;

  Map<String, Object?> toJson();

  static String? _reason(String? r) => r == null || r.trim().isEmpty ? null : r.trim();

  /// Reads a change back (the fake server and the tests). Unknown ops are null.
  static ContentChange? fromJson(Map<String, dynamic> j) {
    final reason = j['reason'] as String?;
    final lang = BlockLanguage.parse(j['lang'] as String?);
    return switch (j['op']) {
      'add_block' => AddBlockChange(
        afterKey: j['after_key'] as String? ?? '',
        bodyAr: j['body_ar'] as String? ?? '',
        bodyEn: j['body_en'] as String? ?? '',
        reason: reason,
      ),
      'append' when lang != null => AppendChange(key: j['key'] as String? ?? '', lang: lang, text: j['text'] as String? ?? '', reason: reason),
      'replace' when lang != null => ReplaceChange(key: j['key'] as String? ?? '', lang: lang, text: j['text'] as String? ?? '', reason: reason),
      'remove_block' => RemoveBlockChange(key: j['key'] as String? ?? '', reason: reason),
      _ => null,
    };
  }
}

/// Mode A: a new additions block (the server keys it `x<n>`) after [afterKey].
final class AddBlockChange extends ContentChange {
  const AddBlockChange({required this.afterKey, required this.bodyAr, required this.bodyEn, super.reason});

  final String afterKey;
  final String bodyAr;
  final String bodyEn;

  @override
  String get targetKey => afterKey;

  @override
  String get op => 'add_block';

  @override
  Map<String, Object?> toJson() => {'op': op, 'after_key': afterKey, 'body_ar': bodyAr, 'body_en': bodyEn, 'reason': ContentChange._reason(reason)};

  AddBlockChange copyWith({String? bodyAr, String? bodyEn}) =>
      AddBlockChange(afterKey: afterKey, bodyAr: bodyAr ?? this.bodyAr, bodyEn: bodyEn ?? this.bodyEn, reason: reason);
}

/// Mode A: text added at the end of an `addition_only` or `editable` block, as a new paragraph.
final class AppendChange extends ContentChange {
  const AppendChange({required this.key, required this.lang, required this.text, super.reason});

  final String key;
  final BlockLanguage lang;
  final String text;

  @override
  String get targetKey => key;

  @override
  String get op => 'append';

  @override
  Map<String, Object?> toJson() => {'op': op, 'key': key, 'lang': lang.name, 'text': text, 'reason': ContentChange._reason(reason)};
}

/// Mode B: the whole text of an `editable` block in one language.
final class ReplaceChange extends ContentChange {
  const ReplaceChange({required this.key, required this.lang, required this.text, super.reason});

  final String key;
  final BlockLanguage lang;
  final String text;

  @override
  String get targetKey => key;

  @override
  String get op => 'replace';

  @override
  Map<String, Object?> toJson() => {'op': op, 'key': key, 'lang': lang.name, 'text': text, 'reason': ContentChange._reason(reason)};
}

/// Removes a block that is not mandatory; a `deletion_restricted` one needs a [reason].
final class RemoveBlockChange extends ContentChange {
  const RemoveBlockChange({required this.key, super.reason});

  final String key;

  @override
  String get targetKey => key;

  @override
  String get op => 'remove_block';

  @override
  Map<String, Object?> toJson() => {'op': op, 'key': key, 'reason': ContentChange._reason(reason)};
}

/// A change the server refused: its position in `changes` and the code (`details.changes`, or a field code of
/// `changes.N.*` in a 422 `validation_failed`).
@freezed
abstract class ChangeError with _$ChangeError {
  const factory ChangeError({required int index, required String code}) = _ChangeError;
}

/// A row of `GET /dc/consents/{id}/customizations`.
@freezed
abstract class CustomizationRevision with _$CustomizationRevision {
  const factory CustomizationRevision({
    required int revisionNo,
    @Default(CustomizationMode.other) CustomizationMode mode,
    String? authorId,
    @Default('') String authorName,
    DateTime? createdAt,
    @Default(false) bool isCurrent,
    @Default(0) int changesCount,
  }) = _CustomizationRevision;

  const CustomizationRevision._();

  static CustomizationRevision fromJson(Map<String, dynamic> j) {
    final author = j['author'] is Map ? (j['author'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return CustomizationRevision(
      revisionNo: (j['revision_no'] as num?)?.toInt() ?? 1,
      mode: CustomizationMode.parse(j['mode'] as String?),
      authorId: author['id'] as String?,
      authorName: author['name'] as String? ?? '',
      createdAt: parseDate(j['created_at']),
      isCurrent: j['is_current'] == true,
      changesCount: (j['changes_count'] as num?)?.toInt() ?? 0,
    );
  }
}

/// A review flag (`warnings`): a changed block whose policy sends changes to the admin queue. It does not block signing.
@freezed
abstract class CustomizationWarning with _$CustomizationWarning {
  const factory CustomizationWarning({String? key, @Default('review_on_change') String code}) = _CustomizationWarning;

  static CustomizationWarning fromJson(Object? j) => switch (j) {
    final Map<dynamic, dynamic> m => CustomizationWarning(key: (m['key'] ?? m['block_key']) as String?, code: m['code'] as String? ?? 'review_on_change'),
    final String s => CustomizationWarning(key: s),
    _ => const CustomizationWarning(),
  };
}

/// The result of saving or resetting: the new revision and its document.
@freezed
abstract class CustomizationResult with _$CustomizationResult {
  const factory CustomizationResult({
    required int revisionNo,
    required ConsentDocument document,
    @Default(<CustomizationWarning>[]) List<CustomizationWarning> warnings,
  }) = _CustomizationResult;

  static CustomizationResult fromJson(Map<String, dynamic> j) {
    final document = ConsentDocument.fromJson(j['document'] is Map ? (j['document'] as Map).cast<String, dynamic>() : const {});
    return CustomizationResult(
      revisionNo: (j['revision_no'] as num?)?.toInt() ?? document.revisionNo,
      document: document,
      warnings: [for (final w in (j['warnings'] as List?) ?? const []) CustomizationWarning.fromJson(w)],
    );
  }
}

/// `status` of a block in the diff.
enum DiffStatus {
  added,
  removed,
  modified;

  static DiffStatus? parse(String? v) => switch (v) {
    'added' => added,
    'removed' => removed,
    'modified' => modified,
    _ => null,
  };
}

enum DiffOpKind {
  equal,
  insert,
  delete;

  static DiffOpKind parse(String? v) => switch (v) {
    'insert' => insert,
    'delete' => delete,
    _ => equal,
  };
}

/// One run of a word-level diff.
@freezed
abstract class DiffOp with _$DiffOp {
  const factory DiffOp(DiffOpKind kind, String text) = _DiffOp;

  static DiffOp fromJson(Map<String, dynamic> j) => DiffOp(DiffOpKind.parse(j['op'] as String?), j['text'] as String? ?? '');
}

/// The diff of one block in one language.
@freezed
abstract class BlockDiff with _$BlockDiff {
  const factory BlockDiff({required String key, required BlockLanguage lang, DiffStatus? status, @Default(<DiffOp>[]) List<DiffOp> ops}) = _BlockDiff;

  const BlockDiff._();

  /// The block (in this language) is new or removed: the server's `status`, else read from the ops.
  bool get isAdded => status == DiffStatus.added || (status == null && ops.isNotEmpty && ops.every((o) => o.kind == DiffOpKind.insert));
  bool get isRemoved => status == DiffStatus.removed || (status == null && ops.isNotEmpty && ops.every((o) => o.kind == DiffOpKind.delete));
}

/// One saved change (`consent_content_changes`): its type (`added`, `modified`, `removed`; per language), both texts,
/// the reason, the author and the time. [op] holds the type.
@freezed
abstract class ChangeRow with _$ChangeRow {
  const factory ChangeRow({
    int? revisionNo,
    required String op,
    String? key,
    BlockLanguage? lang,
    String? before,
    String? after,
    String? reason,
    @Default('') String authorName,
    DateTime? createdAt,
    @Default(false) bool reviewFlag,
  }) = _ChangeRow;

  static ChangeRow fromJson(Map<String, dynamic> j) {
    final author = j['author'] is Map ? (j['author'] as Map).cast<String, dynamic>() : const <String, dynamic>{};
    return ChangeRow(
      revisionNo: (j['revision_no'] as num?)?.toInt(),
      op: (j['type'] ?? j['op']) as String? ?? '',
      key: (j['key'] ?? j['block_key']) as String?,
      lang: BlockLanguage.parse(j['lang'] as String?),
      before: (j['original_text'] ?? j['before']) as String?,
      after: (j['new_text'] ?? j['after']) as String?,
      reason: j['reason'] as String?,
      authorName: author['name'] as String? ?? j['author_name'] as String? ?? '',
      createdAt: parseDate(j['created_at']),
      reviewFlag: j['review_flag'] == true,
    );
  }
}

/// `GET /dc/consents/{id}/customizations/diff`.
@freezed
abstract class CustomizationDiff with _$CustomizationDiff {
  const factory CustomizationDiff({@Default(<BlockDiff>[]) List<BlockDiff> blocks, @Default(<ChangeRow>[]) List<ChangeRow> changes}) = _CustomizationDiff;

  static CustomizationDiff fromJson(Map<String, dynamic> j) => CustomizationDiff(
    blocks: [
      for (final b in (j['blocks'] as List?) ?? const [])
        if (b is Map && BlockLanguage.parse(b['lang'] as String?) != null)
          BlockDiff(
            key: b['key'] as String? ?? '',
            lang: BlockLanguage.parse(b['lang'] as String?)!,
            status: DiffStatus.parse(b['status'] as String?),
            ops: [
              for (final o in (b['ops'] as List?) ?? const [])
                if (o is Map) DiffOp.fromJson(o.cast<String, dynamic>()),
            ],
          ),
    ],
    changes: [
      for (final c in (j['changes'] as List?) ?? const [])
        if (c is Map) ChangeRow.fromJson(c.cast<String, dynamic>()),
    ],
  );
}

DateTime? parseDate(Object? v) => v is String ? DateTime.tryParse(v)?.toUtc() : null;

/// §10 on the wire. The fake repository implements it too, so customisation works offline.
abstract interface class CustomizationRepository {
  /// `GET /dc/consents/{id}/customizations`.
  Future<List<CustomizationRevision>> revisions(String consentId);

  /// `POST /dc/consents/{id}/customizations`. 409 `revision_conflict` (`details.current_revision_no`) when
  /// [baseRevisionNo] is no longer current; 422 with `details.changes: [{index, code}]` when changes are refused.
  Future<CustomizationResult> save(
    String consentId, {
    required int baseRevisionNo,
    CustomizationMode mode = CustomizationMode.savedVersion,
    required List<ContentChange> changes,
  });

  /// `GET /dc/consents/{id}/customizations/diff`, from revision 1 to the current one unless given.
  Future<CustomizationDiff> diff(String consentId, {int? from, int? to});

  /// `POST /dc/consents/{id}/customizations/reset`: a new revision equal to revision 1. With [baseRevisionNo], the
  /// same `revision_conflict` check as a save.
  Future<CustomizationResult> reset(String consentId, {int? baseRevisionNo});

  /// `POST /dc/consents/{id}/customizations/submit-for-review`; returns the proposal id. Keys: 1–30 template blocks of
  /// one template that differ from revision 1 (422 `validation_failed`: `block_keys.N` `not_found` / `not_proposable`
  /// / `unchanged`, `block_keys` `mixed_templates`); the note is optional.
  Future<String> submitForReview(String consentId, {required List<String> blockKeys, String? note});
}
