import '../../consents/domain/consent_models.dart';
import '../../library/domain/library_models.dart';
import 'customization_models.dart';

/// The edit policies of §10 and the text subset, as the server applies them (docs/dental-consent-api.md §10,
/// "Details settled while building"). The server is the authority; the app mirrors the rules to show the live result
/// and to offer only what a block allows. The fake server uses the same code, strictly.
abstract final class ChangeRules {
  /// Characters per block and language.
  static const maxLength = 4000;

  /// Characters of a reason.
  static const maxReason = 500;

  /// Changes in one request.
  static const maxChanges = 50;

  /// The section type (and group) of a doctor's additions block.
  static const additionsType = 'additions';

  /// Per-change codes (`details.changes[].code`), in the order the server checks them.
  static const blockNotFound = 'block_not_found';
  static const blockLocked = 'block_locked';
  static const advancedModeRequired = 'advanced_mode_required';
  static const additionOnly = 'addition_only';
  static const blockMandatory = 'block_mandatory';
  static const reasonRequired = 'reason_required';
  static const textTooLong = 'text_too_long';
  static const noChange = 'no_change';

  /// Field codes of a 422 `validation_failed` on `changes.N.text` / `body_ar` / `body_en` / `reason`.
  static const required = 'required';
  static const max = 'max';
  static const htmlNotAllowed = 'html_not_allowed';
  static const unclosedBold = 'unclosed_bold';
  static const placeholderNotAllowed = 'placeholder_not_allowed';

  static final _html = RegExp(r'<\s*/?\s*[A-Za-z!][^>]*>');
  static final _placeholder = RegExp(r'\{\{|\}\}');

  /// The field code for a text outside the subset (paragraphs, `- ` bullets, `**bold**` closed on its line, no HTML,
  /// no `{{…}}`, at most [maxLength] characters), or null when it is fine. An empty text is [required] unless
  /// [allowEmpty].
  static String? checkText(String text, {bool allowEmpty = false}) {
    final t = normalize(text);
    if (t.isEmpty) return allowEmpty ? null : required;
    if (t.length > maxLength) return max;
    if (_html.hasMatch(t)) return htmlNotAllowed;
    if (_placeholder.hasMatch(t)) return placeholderNotAllowed;
    for (final line in t.split('\n')) {
      if ('**'.allMatches(line).length.isOdd) return unclosedBold;
    }
    return null;
  }

  /// Line endings unified and the text trimmed, as the server stores it.
  static String normalize(String text) => text.replaceAll('\r\n', '\n').replaceAll('\r', '\n').trim();

  static String? _reason(String? r) => r == null || r.trim().isEmpty ? null : r.trim();

  static bool isAddition(String key) => RegExp(r'^x\d+$').hasMatch(key);

  /// Whether [changes] can be saved in mode A (`additional_text`, §10): only additions blocks and appended text; a
  /// `replace` or `remove_block` of a template block needs `advanced` or `saved_version` (the doctor's own `x<n>`
  /// blocks may be changed in any mode).
  static bool additionsOnly(List<ContentChange> changes) => changes.every(
    (c) => switch (c) {
      AddBlockChange() || AppendChange() => true,
      ReplaceChange(:final key) || RemoveBlockChange(:final key) => isAddition(key),
    },
  );

  /// What a block allows (the policy table of §10). The doctor's additions blocks are editable and removable.
  static bool canAppend(ConsentBlock b) =>
      b.editPolicy == EditPolicy.editable || b.editPolicy == EditPolicy.additionOnly || b.editPolicy == EditPolicy.deletionRestricted;
  static bool canReplace(ConsentBlock b) => b.editPolicy == EditPolicy.editable || b.editPolicy == EditPolicy.deletionRestricted;
  static bool canRemove(ConsentBlock b) => !b.mandatory && (b.editPolicy == EditPolicy.editable || b.editPolicy == EditPolicy.deletionRestricted);

  /// `deletion_restricted`: replacing or removing it needs a reason.
  static bool needsReason(ConsentBlock b) => b.editPolicy == EditPolicy.deletionRestricted;

  /// A text appended to [existing]: on a new line after it, as the server does.
  static String appended(String existing, String text) => existing.isEmpty ? normalize(text) : '$existing\n${normalize(text)}';

  static String text(ConsentBlock b, BlockLanguage lang) => lang == BlockLanguage.ar ? b.bodyAr : b.bodyEn;

  static ConsentBlock withText(ConsentBlock b, BlockLanguage lang, String text) =>
      lang == BlockLanguage.ar ? b.copyWith(bodyAr: text) : b.copyWith(bodyEn: text);

  /// The number of the next additions block: one more than any `x<n>` in [blocks].
  static int nextAdditionNo(List<ConsentBlock> blocks) {
    var next = 1;
    for (final b in blocks) {
      final n = additionNo(b.key);
      if (n != null && n >= next) next = n + 1;
    }
    return next;
  }

  static int? additionNo(String key) => isAddition(key) ? int.parse(key.substring(1)) : null;

  /// The doctor's own block, in the shape the server gives it.
  static ConsentBlock additionBlock(String key, String bodyAr, String bodyEn) =>
      ConsentBlock(key: key, group: BlockGroup.additions, sectionType: additionsType, editPolicy: EditPolicy.editable, bodyAr: bodyAr, bodyEn: bodyEn);

  /// The request checks the server makes before applying anything (422 `validation_failed`): 1–50 changes, the text
  /// subset on each text, an add_block with at least one text, reasons up to [maxReason]. Field → codes.
  static Map<String, List<String>> validate(List<ContentChange> changes) {
    final out = <String, List<String>>{};
    void add(String field, String? code) {
      if (code != null) out.putIfAbsent(field, () => []).add(code);
    }

    if (changes.isEmpty) add('changes', required);
    if (changes.length > maxChanges) add('changes', max);
    for (final (i, c) in changes.indexed) {
      switch (c) {
        case AddBlockChange(:final bodyAr, :final bodyEn):
          if (normalize(bodyAr).isEmpty && normalize(bodyEn).isEmpty) {
            add('changes.$i.body_ar', required);
          } else {
            add('changes.$i.body_ar', checkText(bodyAr, allowEmpty: true));
            add('changes.$i.body_en', checkText(bodyEn, allowEmpty: true));
          }
        case AppendChange(:final text) || ReplaceChange(:final text):
          add('changes.$i.text', checkText(text));
        case RemoveBlockChange():
          break;
      }
      if ((c.reason?.trim().length ?? 0) > maxReason) add('changes.$i.reason', max);
    }
    return out;
  }

  /// Applies [changes] in order to [blocks] in [mode], each checked against the block as it stands after the
  /// earlier ones, in the server's order: `block_not_found`, `block_locked`, `advanced_mode_required`, then the
  /// operation's own rules, `text_too_long` and `no_change`. With [strict] (the server), any refused change means
  /// nothing is applied; otherwise (the editor's live view) refused changes are skipped. New blocks are keyed `x<n>`
  /// from [firstAdditionNo]. The text checks of [validate] are not repeated here.
  static ChangeApplication apply(
    List<ConsentBlock> blocks,
    List<ContentChange> changes, {
    CustomizationMode mode = CustomizationMode.savedVersion,
    bool strict = true,
    int? firstAdditionNo,
  }) {
    final out = [...blocks];
    final errors = <ChangeError>[];
    final warnings = <String>[];
    final keys = <String?>[];
    final rows = <AppliedRow>[];
    var nextNo = firstAdditionNo ?? nextAdditionNo(blocks);

    int find(String key) => out.indexWhere((b) => b.key == key);
    void row(int index, String key, BlockLanguage lang, String type, String? before, String? after, String? reason, bool review) {
      rows.add(AppliedRow(index: index, key: key, lang: lang, type: type, before: before, after: after, reason: reason, reviewFlag: review));
      if (review && !warnings.contains(key)) warnings.add(key);
    }

    for (final (index, change) in changes.indexed) {
      final reason = _reason(change.reason);
      String? code;
      if (change case AddBlockChange(:final afterKey, :final bodyAr, :final bodyEn)) {
        final at = find(afterKey);
        if (at < 0) {
          keys.add(null);
          code = blockNotFound;
        } else {
          final key = 'x${nextNo++}';
          keys.add(key);
          final block = additionBlock(key, normalize(bodyAr), normalize(bodyEn));
          out.insert(at + 1, block);
          for (final lang in BlockLanguage.values) {
            final t = text(block, lang);
            if (t.isNotEmpty) row(index, key, lang, 'added', null, t, reason, false);
          }
        }
      } else {
        final key = change.targetKey;
        keys.add(key);
        final at = find(key);
        final block = at < 0 ? null : out[at];
        if (block == null) {
          code = blockNotFound;
        } else if (block.editPolicy == EditPolicy.locked || block.editPolicy == EditPolicy.other) {
          code = blockLocked;
        } else if (change is! AppendChange && mode == CustomizationMode.additionalText && !isAddition(key)) {
          code = advancedModeRequired;
        } else {
          final policy = block.editPolicy;
          switch (change) {
            case AppendChange(:final lang, text: final t):
              final old = text(block, lang);
              final next = appended(old, t);
              if (next.length > maxLength) {
                code = textTooLong;
              } else {
                out[at] = withText(block, lang, next);
                row(index, key, lang, 'added', old.isEmpty ? null : old, next, reason, block.reviewOnChange);
              }
            case ReplaceChange(:final lang, text: final t):
              final old = text(block, lang);
              final next = normalize(t);
              if (policy == EditPolicy.additionOnly) {
                code = additionOnly;
              } else if (policy == EditPolicy.deletionRestricted && reason == null) {
                code = reasonRequired;
              } else if (next.length > maxLength) {
                code = textTooLong;
              } else if (old == next) {
                code = noChange;
              } else {
                out[at] = withText(block, lang, next);
                row(index, key, lang, 'modified', old.isEmpty ? null : old, next, reason, block.reviewOnChange);
              }
            case RemoveBlockChange():
              if (block.mandatory) {
                code = blockMandatory;
              } else if (policy == EditPolicy.additionOnly) {
                code = additionOnly;
              } else if (policy == EditPolicy.deletionRestricted && reason == null) {
                code = reasonRequired;
              } else {
                out.removeAt(at);
                for (final lang in BlockLanguage.values) {
                  final old = text(block, lang);
                  if (old.isNotEmpty) row(index, key, lang, 'removed', old, null, reason, block.reviewOnChange);
                }
              }
            case AddBlockChange():
              break;
          }
        }
      }
      if (code != null) errors.add(ChangeError(index: index, code: code));
    }
    if (strict && errors.isNotEmpty) {
      return ChangeApplication(blocks: blocks, errors: errors, warnings: const [], changeKeys: keys, rows: const []);
    }
    return ChangeApplication(blocks: out, errors: errors, warnings: warnings, changeKeys: keys, rows: rows);
  }
}

/// One change row (`consent_content_changes`) of an applied change: `added`, `modified` or `removed`, per language.
class AppliedRow {
  const AppliedRow({
    required this.index,
    required this.key,
    required this.lang,
    required this.type,
    this.before,
    this.after,
    this.reason,
    this.reviewFlag = false,
  });

  /// The change it comes from.
  final int index;
  final String key;
  final BlockLanguage lang;
  final String type;
  final String? before;
  final String? after;
  final String? reason;
  final bool reviewFlag;
}

/// What [ChangeRules.apply] produced.
class ChangeApplication {
  const ChangeApplication({required this.blocks, required this.errors, required this.warnings, required this.changeKeys, required this.rows});

  final List<ConsentBlock> blocks;
  final List<ChangeError> errors;

  /// Keys of changed blocks whose policy flags changes for review.
  final List<String> warnings;

  /// For each change, the block it is about (an added block's own key), or null when its anchor is missing.
  final List<String?> changeKeys;
  final List<AppliedRow> rows;
}
