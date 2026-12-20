import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../case_wizard/domain/document_picker.dart';
import '../../case_wizard/presentation/wizard_controller.dart';
import '../domain/case_models.dart';
import 'cases_providers.dart';

part 'new_stage_controller.freezed.dart';
part 'new_stage_controller.g.dart';

@freezed
abstract class NewStageState with _$NewStageState {
  const factory NewStageState({
    @Default(CaseStage.statement) CaseStage stage,
    DateTime? receivedOn,
    @Default('') String referenceNo,
    @Default('') String notes,
    @Default([]) List<CaseDocument> documents,
    @Default(false) bool picking,
    @Default(false) bool submitting,

    /// Set once the stage exists on the server: a retry after a failed upload continues with it.
    String? stageId,
    @Default(<String>{}) Set<String> uploaded,
    String? failedDocumentId,
  }) = _NewStageState;

  const NewStageState._();

  /// Something new must come with the stage: its documents, or notes on what happened.
  bool get valid => receivedOn != null && (documents.isNotEmpty || notes.trim().length >= 10);
}

/// «إضافة مرحلة»: creates the stage (once), uploads its documents, then starts its analysis, like the case wizard.
@riverpod
class NewStageController extends _$NewStageController {
  @override
  NewStageState build(String caseId) => NewStageState(receivedOn: DateTime.now());

  void update(NewStageState Function(NewStageState s) change) => state = change(state);

  Future<void> pick(PickSource source) async {
    state = state.copyWith(picking: true);
    try {
      final doc = await ref.read(documentPickerProvider).pick(source);
      if (!ref.mounted) return;
      if (doc != null) state = state.copyWith(documents: [...state.documents, doc]);
    } finally {
      if (ref.mounted) state = state.copyWith(picking: false);
    }
  }

  void removeDocument(String id) {
    if (state.uploaded.contains(id)) return;
    state = state.copyWith(documents: state.documents.where((d) => d.id != id).toList(), failedDocumentId: null);
  }

  /// Returns the new stage's id once its analysis has started.
  Future<String> submit() async {
    state = state.copyWith(submitting: true, failedDocumentId: null);
    try {
      final repo = ref.read(casesRepositoryProvider);
      var stageId = state.stageId;
      if (stageId == null) {
        final created = await repo.addStage(
          caseId,
          NewStageInput(stage: state.stage, receivedOn: state.receivedOn ?? DateTime.now(), referenceNo: state.referenceNo, notes: state.notes),
        );
        stageId = created.id;
        invalidateCases(ref, caseId);
        if (!ref.mounted) return stageId;
        state = state.copyWith(stageId: stageId);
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
