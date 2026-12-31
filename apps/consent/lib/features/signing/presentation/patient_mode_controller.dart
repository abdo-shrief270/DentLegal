import 'dart:typed_data';

import 'package:dl_core/api/api_error.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../consents/domain/consent_models.dart';
import '../domain/document_hash.dart';
import '../domain/signing_models.dart';
import 'signing_providers.dart';

part 'patient_mode_controller.g.dart';

/// Where patient mode is.
enum PatientStep {
  /// Staff choose who signs (before the device is handed over).
  signatory,

  /// The patient reads the whole document.
  reading,

  /// The signature, the confirmation box and «تأكيد الموافقة».
  signing,

  /// Confirmed: hand the device back to the doctor.
  handBack,

  /// The patient declined: hand the device back.
  declined,

  /// The record changed under the session (a stale revision, another document, a status the step can't follow): hand
  /// the device back to staff.
  interrupted,
}

class PatientModeState {
  const PatientModeState({
    this.step = PatientStep.signatory,
    this.busy = false,
    this.error,
    this.session,
    this.document,
    this.documentSha256,
    this.reachedEnd = false,
    this.signatureAccepted = false,
    this.agreed = false,
  });

  final PatientStep step;
  final bool busy;

  /// The last failure, shown on the current step.
  final Object? error;
  final SigningSession? session;
  final ConsentDocument? document;

  /// `document_sha256` of the document as presented (contract §11), sent with `review-complete` and `confirm`.
  final String? documentSha256;

  /// The text was scrolled to the end.
  final bool reachedEnd;

  /// The server accepted the uploaded signature.
  final bool signatureAccepted;

  /// «قرأت نص الإقرار المعروض وأوافق عليه», unticked until the patient ticks it.
  final bool agreed;

  /// The device is the patient's: leaving needs the staff lock.
  bool get locked => step != PatientStep.signatory;

  bool get canConfirm => step == PatientStep.signing && signatureAccepted && agreed && !busy;

  PatientModeState copyWith({
    PatientStep? step,
    bool? busy,
    Object? error,
    bool clearError = false,
    SigningSession? session,
    ConsentDocument? document,
    String? documentSha256,
    bool? reachedEnd,
    bool? signatureAccepted,
    bool? agreed,
  }) => PatientModeState(
    step: step ?? this.step,
    busy: busy ?? this.busy,
    error: clearError ? null : error ?? this.error,
    session: session ?? this.session,
    document: document ?? this.document,
    documentSha256: documentSha256 ?? this.documentSha256,
    reachedEnd: reachedEnd ?? this.reachedEnd,
    signatureAccepted: signatureAccepted ?? this.signatureAccepted,
    agreed: agreed ?? this.agreed,
  );
}

/// The patient signing session of one record (contract §11, plan §8.2): present → read to the end → review-complete →
/// signature → tick the box → confirm, or decline. Held in memory for the screen only; the signature image is not kept
/// here once uploaded.
@riverpod
class PatientMode extends _$PatientMode {
  @override
  PatientModeState build(String consentId) => const PatientModeState();

  int get _revision => state.document!.revisionNo;

  Future<T?> _run<T>(Future<T> Function() call) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      return await call();
    } on Object catch (e) {
      if (!ref.mounted) return null;
      state = state.copyWith(busy: false, error: e, step: _interrupts(e) ? PatientStep.interrupted : null);
      return null;
    }
  }

  /// The failures after which the session can't go on with this document.
  static bool _interrupts(Object e) => e is ApiError && const {'revision_conflict', 'document_changed', 'invalid_transition', 'invalid_state'}.contains(e.code);

  /// `present` with the signatory staff chose. A failure here stays on the signatory step (nothing was handed over).
  Future<void> present(SignatoryInput signatory) async {
    state = state.copyWith(busy: true, clearError: true);
    try {
      final presented = await ref.read(signingRepositoryProvider).present(consentId, signatory);
      if (!ref.mounted) return;
      state = PatientModeState(
        step: PatientStep.reading,
        session: presented.session,
        document: presented.document,
        documentSha256: DocumentHash.ofJson(presented.documentJson),
      );
    } on Object catch (e) {
      if (!ref.mounted) return;
      state = state.copyWith(busy: false, error: e);
    }
  }

  void reachedEnd() {
    if (!ref.mounted) return;
    if (!state.reachedEnd && state.step == PatientStep.reading) state = state.copyWith(reachedEnd: true);
  }

  /// `review-complete`, once the text was scrolled to the end.
  Future<void> finishReading() async {
    if (!state.reachedEnd || state.busy) return;
    final session = await _run(
      () => ref.read(signingRepositoryProvider).reviewComplete(consentId, revisionNo: _revision, documentSha256: state.documentSha256!),
    );
    if (session == null || !ref.mounted) return;
    state = state.copyWith(step: PatientStep.signing, busy: false, session: session);
  }

  /// Uploads the drawn signature. True when the server accepted it.
  Future<bool> uploadSignature(Uint8List png) async {
    final session = await _run(() => ref.read(signingRepositoryProvider).uploadSignature(consentId, png: png, revisionNo: _revision));
    if (session == null || !ref.mounted) return false;
    state = state.copyWith(busy: false, session: session, signatureAccepted: true);
    return true;
  }

  /// Draw again: the accepted signature no longer counts, and the box is unticked.
  void redraw() => state = state.copyWith(signatureAccepted: false, agreed: false, clearError: true);

  void setAgreed(bool value) => state = state.copyWith(agreed: value);

  /// `confirm` with the revision and hash of the document the patient saw, and `agreed: true`. Only once the
  /// signature is accepted and the box ticked.
  Future<void> confirm() async {
    if (!state.canConfirm) return;
    final session = await _run(() => ref.read(signingRepositoryProvider).confirm(consentId, revisionNo: _revision, documentSha256: state.documentSha256!));
    if (session == null || !ref.mounted) return;
    state = state.copyWith(step: PatientStep.handBack, busy: false, session: session);
  }

  /// «لا أوافق», with an optional reason.
  Future<void> decline(DeclineReason? reason) async {
    final done = await _run(() async {
      await ref.read(signingRepositoryProvider).decline(consentId, reason: reason);
      return true;
    });
    if (done == null || !ref.mounted) return;
    state = state.copyWith(step: PatientStep.declined, busy: false);
  }
}
