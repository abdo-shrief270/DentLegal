import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../case_wizard/domain/document_picker.dart';
import '../../case_wizard/presentation/wizard_controller.dart';
import '../domain/case_models.dart';
import '../domain/case_stages.dart';
import 'cases_providers.dart';

part 'new_stage_controller.freezed.dart';
part 'new_stage_controller.g.dart';

/// «إضافة مرحلة» in two steps: the stage (the usual next ones first), then its requirements.
@freezed
abstract class NewStageState with _$NewStageState {
  const factory NewStageState({
    @Default(1) int step,
    CaseStage? stage,
    @Default('') String authority,
    @Default('') String referenceNo,
    DateTime? receivedOn,
    @Default(<String, String>{}) Map<String, String> stageData,
    @Default('') String notes,
    @Default([]) List<CaseDocument> documents,
    @Default(<String, String>{}) Map<String, String> documentFor,
    @Default('stage') String? openTask,
    @Default(false) bool picking,
    @Default(false) bool submitting,

    /// Set once the stage exists on the server: a retry after a failed upload continues with it.
    String? stageId,
    @Default(<String>{}) Set<String> uploaded,
    String? failedDocumentId,
  }) = _NewStageState;

  const NewStageState._();

  bool get guidanceOnly => stage?.guidanceOnly ?? false;

  /// The checklist. The medical record is usually in an earlier stage's file already, so it is optional here.
  List<StageRequirement> get requirements => [
    for (final r in stage?.requirements ?? const <StageRequirement>[]) r.key == 'medical_record' ? r.copyWith(required: false) : r,
  ];

  List<CaseDocument> filesFor(String key) => [
    for (final d in documents)
      if (documentFor[d.id] == key) d,
  ];

  bool get stageDataDone => stage != null && stageDataComplete(stage!, authority: authority, referenceNo: referenceNo, receivedOn: receivedOn, data: stageData);

  int get tasksTotal => 1 + requirements.where((r) => r.required).length;

  int get tasksDone => (stageDataDone ? 1 : 0) + requirements.where((r) => r.required && filesFor(r.key).isNotEmpty).length;

  int get tasksLeft => tasksTotal - tasksDone;

  bool get valid => stage != null && tasksLeft == 0;

  Map<String, String> get cleanStageData => {
    for (final f in stage?.fields ?? const <StageField>[])
      if ((stageData[f.key] ?? '').trim().isNotEmpty) f.key: stageData[f.key]!.trim(),
  };
}

/// Creates the stage (once), uploads its documents, then starts its analysis, like the case wizard. A settlement
/// stops after creating the stage: it is guidance only.
@riverpod
class NewStageController extends _$NewStageController {
  @override
  NewStageState build(String caseId) {
    // The body and reference carry over from the latest stage; the dentist changes them when the stage moves on.
    final c = ref.read(caseDetailProvider(caseId)).value;
    return NewStageState(receivedOn: DateTime.now(), authority: c?.authority ?? '', referenceNo: c?.complaintNo ?? '');
  }

  void update(NewStageState Function(NewStageState s) change) => state = change(state);

  /// Fills the body and reference from the latest stage once the case has loaded (before the form shows).
  void prefill(DentalCase c) {
    if (state.authority.isEmpty && state.referenceNo.isEmpty) state = state.copyWith(authority: c.authority, referenceNo: c.complaintNo);
  }

  void pickStage(CaseStage stage) {
    final sameGroup = state.stage?.group == stage.group;
    state = state.copyWith(stage: stage, stageData: sameGroup ? state.stageData : const {}, openTask: 'stage');
  }

  void setStageField(String key, String value) => state = state.copyWith(stageData: {...state.stageData, key: value});

  void toggleTask(String task) => state = state.copyWith(openTask: state.openTask == task ? null : task);

  void next() => state = state.copyWith(step: 2);

  void back() => state = state.copyWith(step: state.stageId == null ? 1 : 2);

  /// Attaches the picked files to the checklist item [requirementKey], each its own document (several photos from one
  /// import from the photo library), up to the case's file limit. Returns what to tell the dentist (several attached,
  /// some refused or left out), or null.
  Future<String?> pick(PickSource source, {String requirementKey = 'other'}) async {
    final room = maxDocumentsPerCase - state.documents.length;
    if (room <= 0) return 'الحد الأقصى $maxDocumentsPerCase مستندًا لكل قضية.';
    final limit = room < maxPhotosPerPick ? room : maxPhotosPerPick;
    state = state.copyWith(picking: true);
    try {
      final result = await ref.read(documentPickerProvider).pick(source, max: limit);
      if (!ref.mounted) return null;
      final docs = [for (final d in result.documents) d.copyWith(kind: d.kind == DocumentKind.other ? documentKindFor(requirementKey) : d.kind)];
      state = state.copyWith(documents: [...state.documents, ...docs], documentFor: {...state.documentFor, for (final d in docs) d.id: requirementKey});
      return result.summary(photos: source == PickSource.photo, limit: limit);
    } finally {
      if (ref.mounted) state = state.copyWith(picking: false);
    }
  }

  void removeDocument(String id) {
    if (state.uploaded.contains(id)) return;
    state = state.copyWith(documents: state.documents.where((d) => d.id != id).toList(), failedDocumentId: null);
  }

  /// Returns the new stage's id once its analysis has started (or once it exists, for a settlement).
  Future<String> submit() async {
    state = state.copyWith(submitting: true, failedDocumentId: null);
    try {
      final repo = ref.read(casesRepositoryProvider);
      var stageId = state.stageId;
      if (stageId == null) {
        final created = await repo.addStage(
          caseId,
          NewStageInput(
            stage: state.stage!,
            receivedOn: state.guidanceOnly ? null : (state.receivedOn ?? DateTime.now()),
            authority: state.guidanceOnly ? '' : state.authority,
            referenceNo: state.guidanceOnly ? '' : state.referenceNo,
            notes: state.notes,
            stageData: state.cleanStageData,
          ),
        );
        stageId = created.id;
        invalidateCases(ref, caseId);
        if (!ref.mounted) return stageId;
        state = state.copyWith(stageId: stageId);
        if (state.guidanceOnly) return stageId;
      }
      for (final doc in state.documents) {
        if (state.uploaded.contains(doc.id)) continue;
        try {
          await repo.uploadDocument(stageId, doc);
        } on Object {
          if (ref.mounted) state = state.copyWith(failedDocumentId: doc.id);
          rethrow;
        }
        if (!ref.mounted) return stageId;
        state = state.copyWith(uploaded: {...state.uploaded, doc.id});
      }
      await repo.startAnalysis(stageId);
      invalidateCases(ref, stageId);
      return stageId;
    } finally {
      if (ref.mounted) state = state.copyWith(submitting: false);
    }
  }
}
