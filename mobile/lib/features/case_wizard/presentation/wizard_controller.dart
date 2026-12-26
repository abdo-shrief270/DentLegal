import 'package:dl_core/api/api_config.dart';
import 'package:freezed_annotation/freezed_annotation.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../cases/domain/case_models.dart';
import '../../cases/domain/case_stages.dart';
import '../../cases/presentation/cases_providers.dart';
import '../data/device_document_picker.dart';
import '../data/fake_document_picker.dart';
import '../domain/document_picker.dart';

part 'wizard_controller.freezed.dart';
part 'wizard_controller.g.dart';

@Riverpod(keepAlive: true)
DocumentPicker documentPicker(Ref ref) => ApiConfig.useRealApi ? DeviceDocumentPicker() : FakeDocumentPicker();

/// «قضية جديدة» in three steps: the stage the complaint is at, its requirements as a task list (the stage's data, the
/// case details, the stage's documents), then the review.
@freezed
abstract class WizardState with _$WizardState {
  const factory WizardState({
    @Default(1) int step,

    /// The stage picked in step 1.
    CaseStage? stage,
    @Default('') String authority,
    @Default('') String complaintNo,
    DateTime? receivedOn,
    @Default(<String, String>{}) Map<String, String> stageData,
    @Default('') String title,
    @Default('') String procedure,
    DateTime? procedureDate,
    @Default('') String patientCode,
    @Default(ClaimType.compensation) ClaimType claimType,
    @Default('') String facts,
    @Default([]) List<CaseDocument> documents,

    /// Which checklist item each file was attached to (local id → requirement key).
    @Default(<String, String>{}) Map<String, String> documentFor,

    /// The task opened in «المتطلبات»: `stage`, `case`, or none.
    @Default('stage') String? openTask,
    @Default(false) bool picking,
    @Default(false) bool confirmAccuracy,
    @Default(false) bool confirmProcessing,
    @Default(false) bool submitting,

    /// Set once the case exists on the server: a retry after a failed upload continues with it instead of
    /// creating a second case.
    String? caseId,

    /// Local ids of the files already uploaded to [caseId].
    @Default(<String>{}) Set<String> uploaded,

    /// The file whose upload failed last.
    String? failedDocumentId,
  }) = _WizardState;

  const WizardState._();

  static const steps = 3;

  static final _idOrPhone = RegExp(r'(?<!\d)([12]\d{9}|(?:\+?966|0)?5\d{8})(?!\d)');

  /// Warns when the facts look like they contain a national ID or a phone number (FR-2.2).
  bool get factsContainIdentifier => _idOrPhone.hasMatch(facts);

  /// Created on the server: the details can no longer change, only files can be added.
  bool get created => caseId != null;

  int get pendingUploads => documents.where((d) => !uploaded.contains(d.id)).length;

  /// The settlement: guidance only, so no documents and no analysis.
  bool get guidanceOnly => stage?.guidanceOnly ?? false;

  bool get stageDataDone => stage != null && stageDataComplete(stage!, authority: authority, referenceNo: complaintNo, receivedOn: receivedOn, data: stageData);

  bool get caseDetailsDone =>
      title.trim().length >= 5 && procedure.trim().isNotEmpty && patientCode.trim().isNotEmpty && facts.trim().length >= 20 && !factsContainIdentifier;

  List<StageRequirement> get requirements => stage?.requirements ?? const [];

  List<CaseDocument> filesFor(String key) => [
    for (final d in documents)
      if (documentFor[d.id] == key) d,
  ];

  /// The tasks of «المتطلبات»: the stage's data, the case details, then each required document.
  int get tasksTotal => 2 + requirements.where((r) => r.required).length;

  int get tasksDone => (stageDataDone ? 1 : 0) + (caseDetailsDone ? 1 : 0) + requirements.where((r) => r.required && filesFor(r.key).isNotEmpty).length;

  int get tasksLeft => tasksTotal - tasksDone;

  bool get stepValid => switch (step) {
    1 => stage != null,
    2 => tasksLeft == 0 && (guidanceOnly || documents.isNotEmpty),
    _ => confirmAccuracy && (guidanceOnly || confirmProcessing),
  };

  /// The stage's details as sent: blanks dropped.
  Map<String, String> get cleanStageData => {
    for (final f in stage?.fields ?? const <StageField>[])
      if ((stageData[f.key] ?? '').trim().isNotEmpty) f.key: stageData[f.key]!.trim(),
  };
}

@riverpod
class WizardController extends _$WizardController {
  @override
  WizardState build() => const WizardState();

  void update(WizardState Function(WizardState s) change) => state = change(state);

  void next() => state = state.copyWith(step: (state.step + 1).clamp(1, WizardState.steps));

  /// After the case is created, the details are closed: going back stops at the requirements (the files).
  void back() => state = state.copyWith(step: (state.step - 1).clamp(state.created ? 2 : 1, WizardState.steps));

  /// A different group asks for other details: they start over.
  void pickStage(CaseStage stage) {
    final sameGroup = state.stage?.group == stage.group;
    state = state.copyWith(stage: stage, stageData: sameGroup ? state.stageData : const {}, openTask: 'stage');
  }

  void setStageField(String key, String value) => state = state.copyWith(stageData: {...state.stageData, key: value});

  void toggleTask(String task) => state = state.copyWith(openTask: state.openTask == task ? null : task);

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

  /// Uploaded files stay: they are on the server already.
  void removeDocument(String id) {
    if (state.uploaded.contains(id)) return;
    state = state.copyWith(
      documents: state.documents.where((d) => d.id != id).toList(),
      failedDocumentId: state.failedDocumentId == id ? null : state.failedDocumentId,
    );
  }

  /// Creates the case (once), uploads the files not yet sent, then starts the analysis; returns the case id. A
  /// settlement stops after creating the case: it is guidance only.
  /// On a weak network it stops at the file that failed; calling it again resumes from there.
  Future<String> submit() async {
    state = state.copyWith(submitting: true, failedDocumentId: null);
    try {
      final repo = ref.read(casesRepositoryProvider);
      var caseId = state.caseId;
      if (caseId == null) {
        final now = DateTime.now();
        final created = await repo.createCase(
          NewCaseInput(
            caseType: CaseType.complaint,
            stage: state.stage,
            stageData: state.cleanStageData,
            authority: state.authority.trim(),
            complaintNo: state.complaintNo.trim(),
            receivedOn: state.receivedOn ?? now,
            title: state.title.trim(),
            procedure: state.procedure.trim(),
            procedureDate: state.procedureDate ?? now,
            patientCode: state.patientCode.trim(),
            claimType: state.claimType,
            facts: state.facts.trim(),
          ),
        );
        caseId = created.id;
        ref.invalidate(casesListProvider);
        if (!ref.mounted) return caseId;
        state = state.copyWith(caseId: caseId);
        if (state.guidanceOnly) return caseId;
      }
      for (final doc in state.documents) {
        if (state.uploaded.contains(doc.id)) continue;
        try {
          await repo.uploadDocument(caseId, doc);
        } on Object {
          if (ref.mounted) state = state.copyWith(failedDocumentId: doc.id);
          rethrow;
        }
        if (!ref.mounted) return caseId;
        state = state.copyWith(uploaded: {...state.uploaded, doc.id});
      }
      await repo.startAnalysis(caseId);
      ref.invalidate(casesListProvider);
      return caseId;
    } finally {
      if (ref.mounted) state = state.copyWith(submitting: false);
    }
  }
}
