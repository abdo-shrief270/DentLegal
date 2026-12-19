import 'package:dl_core/api/api_error.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../clinics/presentation/clinic_providers.dart' show dcApiClientProvider;
import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_providers.dart';
import '../data/http_customization_repository.dart';
import '../domain/change_rules.dart';
import '../domain/customization_models.dart';

part 'customize_providers.g.dart';

/// The fake consent repository serves customisation itself (fake mode and the tests); otherwise §10 over HTTP.
@Riverpod(keepAlive: true)
CustomizationRepository customizationRepository(Ref ref) {
  final consents = ref.watch(consentRepositoryProvider);
  if (consents is CustomizationRepository) return consents as CustomizationRepository;
  return HttpCustomizationRepository(ref.watch(dcApiClientProvider));
}

Duration? _noRetry(int retryCount, Object error) => null;

/// The revisions of a record, newest first.
@Riverpod(retry: _noRetry)
Future<List<CustomizationRevision>> customizationRevisions(Ref ref, String consentId) async {
  final list = await ref.watch(customizationRepositoryProvider).revisions(consentId);
  return [...list]..sort((a, b) => b.revisionNo.compareTo(a.revisionNo));
}

/// The current revision against revision 1 (the template text).
@Riverpod(retry: _noRetry)
Future<CustomizationDiff> customizationDiff(Ref ref, String consentId) => ref.watch(customizationRepositoryProvider).diff(consentId);

/// What the doctor is doing: mode A adds text, mode B edits and removes. The mode the revision is saved in is chosen
/// separately (`CustomizeState.saveMode`).
enum EditorMode { additions, advanced }

/// The editor's local work: the §10 changes made so far, in order, and the server's verdict on them after a refused
/// save. Nothing reaches the server until it is saved as a revision.
class CustomizeState {
  const CustomizeState({
    this.changes = const [],
    this.errors = const [],
    this.mode = EditorMode.additions,
    this.saving = false,
    this.saveMode = CustomizationMode.savedVersion,
  });

  final List<ContentChange> changes;

  /// Per-change refusals from the last save (`details.changes`), by index in [changes].
  final List<ChangeError> errors;
  final EditorMode mode;
  final bool saving;

  /// The `mode` the doctor chose for the revision (§10): `additional_text`, `advanced` or `saved_version` (the
  /// default, «نسخة خاصة بهذا المريض»).
  final CustomizationMode saveMode;

  bool get hasChanges => changes.isNotEmpty;

  /// Mode A is possible only while the changes are additions ([ChangeRules.additionsOnly]).
  bool get additionsOnly => ChangeRules.additionsOnly(changes);

  /// The mode sent: the chosen one, except that a choice of mode A no longer allowed by the changes is sent as
  /// `advanced` (and shown so).
  CustomizationMode get effectiveSaveMode => saveMode == CustomizationMode.additionalText && !additionsOnly ? CustomizationMode.advanced : saveMode;

  CustomizeState copyWith({List<ContentChange>? changes, List<ChangeError>? errors, EditorMode? mode, bool? saving, CustomizationMode? saveMode}) =>
      CustomizeState(
        changes: changes ?? this.changes,
        errors: errors ?? this.errors,
        mode: mode ?? this.mode,
        saving: saving ?? this.saving,
        saveMode: saveMode ?? this.saveMode,
      );
}

/// The editor of one record. It keeps the doctor's changes as a list of §10 operations: a pending change to the same
/// block and language is updated in place rather than stacked, removing a block drops its pending edits, and an
/// unsaved additions block is edited by changing its own `add_block`.
@riverpod
class CustomizeEditor extends _$CustomizeEditor {
  @override
  CustomizeState build(String consentId) => const CustomizeState();

  void setMode(EditorMode mode) => state = state.copyWith(mode: mode);

  /// The `mode` the next save stores (§10).
  void setSaveMode(CustomizationMode mode) => state = state.copyWith(saveMode: mode);

  void _set(List<ContentChange> changes) => state = state.copyWith(changes: changes, errors: const []);

  /// Mode A: a new additions block after [afterKey].
  void addBlock(String afterKey, {required String bodyAr, required String bodyEn}) =>
      _set([...state.changes, AddBlockChange(afterKey: afterKey, bodyAr: bodyAr.trim(), bodyEn: bodyEn.trim())]);

  /// Changes the texts of the unsaved additions block made by change [index]; empty texts drop it.
  void updateAdded(int index, {required String bodyAr, required String bodyEn}) {
    final change = state.changes[index];
    if (change is! AddBlockChange) return;
    final changes = [...state.changes];
    changes[index] = change.copyWith(bodyAr: bodyAr.trim(), bodyEn: bodyEn.trim());
    _set(changes);
  }

  /// Mode A: text appended to [key] in each language given (an empty text drops that language's pending append).
  void append(String key, {required Map<BlockLanguage, String> texts}) {
    var changes = [...state.changes];
    for (final MapEntry(key: lang, value: text) in texts.entries) {
      final at = changes.indexWhere((c) => c is AppendChange && c.key == key && c.lang == lang);
      final next = text.trim().isEmpty ? null : AppendChange(key: key, lang: lang, text: text.trim());
      if (at >= 0) {
        changes = [...changes.take(at), ?next, ...changes.skip(at + 1)];
      } else if (next != null) {
        changes.add(next);
      }
    }
    _set(changes);
  }

  /// Mode B: the whole text of [key] in each language given. A text equal to the block's text before this session's
  /// edits ([original]) needs no change; the pending edits of that language are replaced.
  void replace(String key, {required Map<BlockLanguage, String> texts, required ConsentBlock original, String? reason}) {
    var changes = [...state.changes];
    for (final MapEntry(key: lang, value: text) in texts.entries) {
      changes = [...changes.where((c) => !((c is AppendChange && c.key == key && c.lang == lang) || (c is ReplaceChange && c.key == key && c.lang == lang)))];
      if (ChangeRules.normalize(text) != ChangeRules.text(original, lang)) {
        changes.add(ReplaceChange(key: key, lang: lang, text: text.trim(), reason: reason));
      }
    }
    _set(changes);
  }

  /// Removes [key]: its pending edits go, and a remove operation with the [reason] is added.
  void remove(String key, {String? reason}) =>
      _set([...state.changes.where((c) => c.targetKey != key || c is AddBlockChange), RemoveBlockChange(key: key, reason: reason)]);

  /// Drops change [index] (undo).
  void undo(int index) => _set([...state.changes.take(index), ...state.changes.skip(index + 1)]);

  /// Drops every pending change to [key] (not the additions blocks placed after it).
  void undoBlock(String key) => _set([...state.changes.where((c) => c.targetKey != key || c is AddBlockChange)]);

  void clear() => _set(const []);

  /// Posts the changes on top of [baseRevisionNo] as a new revision in the mode the doctor chose
  /// ([CustomizeState.effectiveSaveMode]). A 422 with `details.changes` is kept on the matching changes, and rethrown,
  /// like every other failure.
  Future<CustomizationResult> save(int baseRevisionNo) async {
    state = state.copyWith(saving: true, errors: const []);
    try {
      final result = await ref
          .read(customizationRepositoryProvider)
          .save(consentId, baseRevisionNo: baseRevisionNo, mode: state.effectiveSaveMode, changes: state.changes);
      if (!ref.mounted) return result;
      state = CustomizeState(mode: state.mode, saveMode: state.saveMode);
      return result;
    } on Object catch (e) {
      if (ref.mounted) state = state.copyWith(saving: false, errors: changeErrorsOf(e));
      rethrow;
    }
  }
}

/// The refused changes of a failed save: `details.changes: [{index, code, message}]` (a 422 whose `error.code` is the
/// first one's code), or the field codes `changes.N.*` of a 422 `validation_failed` (the text checks).
List<ChangeError> changeErrorsOf(Object error) {
  if (error is! ApiError) return const [];
  final out = <ChangeError>[];
  final changes = error.details['changes'];
  if (changes is List) {
    for (final d in changes) {
      if (d is Map && d['index'] is num) out.add(ChangeError(index: (d['index'] as num).toInt(), code: d['code'] as String? ?? 'invalid'));
    }
  }
  final codes = error.details['codes'];
  if (codes is Map) {
    for (final MapEntry(:key, :value) in codes.entries) {
      final m = RegExp(r'^changes\.(\d+)\.').firstMatch('$key');
      if (m == null || value is! List || value.isEmpty) continue;
      out.add(ChangeError(index: int.parse(m[1]!), code: '${value.first}'));
    }
  }
  return out;
}
