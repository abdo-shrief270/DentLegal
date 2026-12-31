import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../core/time/clinic_time.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../../auth/presentation/auth_controller.dart';
import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_providers.dart';
import '../../consents/presentation/consent_routes.dart';
import '../../consents/presentation/widgets/consent_document_view.dart';
import '../../consents/presentation/widgets/consent_ui.dart';
import '../../lifecycle/presentation/lifecycle_errors.dart';
import '../../lifecycle/presentation/lifecycle_providers.dart';
import '../../lifecycle/presentation/lifecycle_routes.dart';
import '../../lifecycle/presentation/widgets/signed_widgets.dart';
import '../../wizard/domain/wizard_state.dart' show newIdempotencyKey;
import '../domain/signing_models.dart';
import 'patient_mode_page.dart' show signatoryRoleLabel;
import 'signing_errors.dart';
import 'signing_providers.dart';
import 'witness_capture_page.dart';
import 'widgets/witnesses_card.dart';

/// The doctor's review of a signed and confirmed consent (`awaiting_doctor_finalization`): the record, the signature
/// from `signing-evidence`, the times in the clinic's time zone, the revision, and the document text the patient
/// confirmed (`GET …/document`). «إرسال للتعديل» returns it to draft. «اعتماد نهائي» (the doctor only; employees don't
/// see it) asks for the staff lock and finalises (§12.1): the PDF can take a few seconds; a failure there leaves the
/// record and the signature as they were, so trying again is safe. Before that, staff or the doctor may add up to two
/// optional witnesses (§11.1), each signing on this device. Screenshots are blocked.
class DoctorReviewPage extends ConsumerStatefulWidget {
  const DoctorReviewPage({super.key, required this.consentId});

  final String consentId;

  @override
  ConsumerState<DoctorReviewPage> createState() => _DoctorReviewPageState();
}

class _DoctorReviewPageState extends ConsumerState<DoctorReviewPage> {
  bool _sending = false;
  bool _finalising = false;
  Object? _finaliseError;

  /// Kept while an attempt's outcome is unknown (no answer), so a retry is replayed rather than repeated; renewed
  /// after the server refused one.
  String _idempotencyKey = newIdempotencyKey();

  String get _id => widget.consentId;

  Future<void> _sendBack() async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('send-back-dialog'),
        title: Text(l10n.signSendBackTitle),
        content: Text(l10n.signSendBackBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.signCancel)),
          FilledButton(key: const Key('send-back-confirm'), onPressed: () => Navigator.of(context).pop(true), child: Text(l10n.signSendBack)),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _sending = true);
    try {
      await ref.read(signingRepositoryProvider).sendBack(_id);
      if (!mounted) return;
      ref
        ..invalidate(consentDetailProvider(_id))
        ..invalidate(consentListProvider);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.signSentBack)));
      context.go(ConsentRoutes.detail(_id));
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _sending = false);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(signingErrorMessage(l10n, e))));
    }
  }

  /// «اعتماد نهائي»: a confirmation, the staff lock, then [_runFinalise].
  Future<void> _finalise() async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('finalise-dialog'),
        icon: const Icon(LucideIcons.stamp),
        title: Text(l10n.finalConfirmTitle),
        content: Text(l10n.finalConfirmBody),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.signCancel)),
          FilledButton(key: const Key('finalise-confirm'), onPressed: () => Navigator.of(context).pop(true), child: Text(l10n.finalConfirmButton)),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    final unlocked = await ref.read(staffVerifierProvider).verify(context);
    if (!unlocked || !mounted) return;
    await _runFinalise();
  }

  /// `finalize` with the revision and hash the patient confirmed. The retry after a PDF failure comes straight here:
  /// the doctor has just unlocked.
  Future<void> _runFinalise() async {
    final evidence = ref.read(signingEvidenceProvider(_id)).value;
    if (evidence == null || _finalising) return;
    setState(() {
      _finalising = true;
      _finaliseError = null;
    });
    try {
      final sha = evidence.documentSha256 ?? (throw const ApiError('document_changed', 'لا يوجد نص مؤكَّد.', status: 409));
      await ref.read(signingRepositoryProvider).finalize(_id, revisionNo: evidence.revisionNo, documentSha256: sha, idempotencyKey: _idempotencyKey);
      if (!mounted) return;
      ref
        ..invalidate(consentDetailProvider(_id))
        ..invalidate(consentListProvider);
      context.go(LifecycleRoutes.done(_id));
    } on Object catch (e) {
      if (!mounted) return;
      if (e is ApiError && e.status != null) _idempotencyKey = newIdempotencyKey();
      setState(() {
        _finalising = false;
        _finaliseError = e;
      });
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final consent = ref.watch(consentDetailProvider(_id));
    final evidence = ref.watch(signingEvidenceProvider(_id));
    final document = ref.watch(consentDocumentProvider(_id));
    final isDoctor = !(ref.watch(authControllerProvider)?.isStaff ?? false);
    final ready = consent.value?.summary.status == ConsentStatus.awaitingDoctorFinalization;
    final error = consent.error ?? evidence.error;
    return PopScope(
      canPop: !_finalising,
      child: ScreenGuard(
        child: Scaffold(
          appBar: AppBar(title: Text(l10n.signReviewTitle), automaticallyImplyLeading: !_finalising),
          body: SafeArea(
            child: switch ((consent, evidence)) {
              _ when _finalising => const _Finalising(),
              // The evidence stays on screen while it is fetched again after a witness was added or removed.
              (AsyncValue(value: final c?, isLoading: false), AsyncValue(value: final e?)) => _Body(
                consent: c,
                evidence: e,
                witnessesEditable: ready && !_finalising,
                document: document,
                onRetryDocument: () => ref.invalidate(consentDocumentProvider(_id)),
                banner: _finaliseError == null ? null : _FinaliseError(error: _finaliseError!, consent: c, onRetry: _runFinalise),
              ),
              _ when error != null && !consent.isLoading && !evidence.isLoading => StateMessage(
                key: const Key('review-error'),
                icon: LucideIcons.triangleAlert,
                color: AppColors.amber600,
                title: signingErrorMessage(l10n, error),
                action: OutlinedButton(
                  onPressed: () => ref
                    ..invalidate(consentDetailProvider(_id))
                    ..invalidate(signingEvidenceProvider(_id)),
                  child: Text(l10n.retry),
                ),
              ),
              _ => const Center(child: CircularProgressIndicator()),
            },
          ),
          bottomNavigationBar: !ready
              ? null
              : Material(
                  color: AppColors.surface,
                  elevation: 6,
                  child: SafeArea(
                    top: false,
                    child: Padding(
                      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                      child: Column(
                        mainAxisSize: MainAxisSize.min,
                        crossAxisAlignment: CrossAxisAlignment.stretch,
                        children: [
                          if (isDoctor)
                            Row(
                              children: [
                                Expanded(
                                  child: OutlinedButton.icon(
                                    key: const Key('review-send-back'),
                                    onPressed: _sending || _finalising ? null : _sendBack,
                                    icon: _sending
                                        ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                                        : const Icon(LucideIcons.undo2, size: 18),
                                    label: Text(l10n.signSendBack, overflow: TextOverflow.ellipsis),
                                  ),
                                ),
                                const SizedBox(width: 8),
                                Expanded(
                                  child: FilledButton.icon(
                                    key: const Key('review-finalise'),
                                    onPressed: _sending || _finalising || evidence.value == null ? null : _finalise,
                                    icon: const Icon(LucideIcons.stamp, size: 18),
                                    label: Text(l10n.signFinalise, overflow: TextOverflow.ellipsis),
                                  ),
                                ),
                              ],
                            ),
                          Padding(
                            padding: EdgeInsets.only(top: isDoctor ? 6 : 2),
                            child: Row(
                              mainAxisAlignment: MainAxisAlignment.center,
                              children: [
                                Icon(isDoctor ? LucideIcons.fileLock : LucideIcons.userRound, size: 13, color: AppColors.muted),
                                const SizedBox(width: 4),
                                Flexible(
                                  child: Text(
                                    isDoctor ? l10n.finalReviewHint : l10n.signReviewDoctorOnly,
                                    key: const Key('review-hint'),
                                    textAlign: TextAlign.center,
                                    style: TextStyle(fontSize: 12, color: AppColors.muted),
                                  ),
                                ),
                              ],
                            ),
                          ),
                        ],
                      ),
                    ),
                  ),
                ),
        ),
      ),
    );
  }
}

/// The PDF is being made: it can take a few seconds.
class _Finalising extends StatelessWidget {
  const _Finalising();

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      key: const Key('finalise-progress'),
      child: Padding(
        padding: const EdgeInsets.all(24),
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 420),
          child: AppCard(
            padding: const EdgeInsets.fromLTRB(20, 26, 20, 22),
            child: Column(
              mainAxisSize: MainAxisSize.min,
              children: [
                const SizedBox.square(dimension: 46, child: CircularProgressIndicator(strokeWidth: 3.5)),
                const SizedBox(height: 18),
                Text(
                  l10n.finalProgressTitle,
                  textAlign: TextAlign.center,
                  style: const TextStyle(fontSize: 17, fontWeight: FontWeight.w800),
                ),
                const SizedBox(height: 6),
                Text(
                  l10n.finalProgressBody,
                  textAlign: TextAlign.center,
                  style: TextStyle(color: AppColors.ink2, fontSize: 13, height: 1.5),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Why the final approval didn't go through, and what to do: try again after a PDF failure (nothing was signed and
/// the signature is kept), open the GA consent first, or send the record back when its text changed.
class _FinaliseError extends StatelessWidget {
  const _FinaliseError({required this.error, required this.consent, required this.onRetry});

  final Object error;
  final Consent consent;
  final VoidCallback onRetry;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final gaId = error is ApiError && (error as ApiError).code == 'ga_not_signed' ? lifecycleErrorRecordId(error) ?? consent.summary.gaConsentId : null;
    final pdf = isPdfFailure(error);
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: LifecycleBanner(
        key: const Key('finalise-error'),
        icon: pdf ? LucideIcons.fileWarning : LucideIcons.triangleAlert,
        color: pdf ? AppColors.amberInk : AppColors.red600,
        background: pdf ? AppColors.amber50 : AppColors.red50,
        border: pdf ? AppColors.amberLine : AppColors.redLine,
        title: pdf ? l10n.finalErrorPdfTitle : l10n.finalErrorTitle,
        body: lifecycleErrorMessage(l10n, error),
        action: pdf
            ? FilledButton.icon(
                key: const Key('finalise-retry'),
                onPressed: onRetry,
                icon: const Icon(LucideIcons.refreshCw, size: 16),
                label: Text(l10n.finalRetry),
              )
            : gaId != null
            ? OutlinedButton.icon(
                key: const Key('finalise-open-ga'),
                onPressed: () => context.push(ConsentRoutes.detail(gaId)),
                icon: const Icon(LucideIcons.bedDouble, size: 16),
                label: Text(l10n.finalOpenGa),
              )
            : null,
      ),
    );
  }
}

class _Body extends StatelessWidget {
  const _Body({
    required this.consent,
    required this.evidence,
    required this.witnessesEditable,
    required this.document,
    required this.onRetryDocument,
    this.banner,
  });

  final Consent consent;
  final SigningEvidence evidence;
  final bool witnessesEditable;
  final AsyncValue<ConsentDocument> document;
  final VoidCallback onRetryDocument;
  final Widget? banner;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final lang = Localizations.localeOf(context).languageCode;
    final s = consent.summary;
    final signatory = evidence.signatory;
    final zone = consent.clinicTimezone;
    String time(DateTime? t) => t == null ? '—' : ltr(ClinicTime.format(t, zone));
    final review = <Widget>[
      ?banner,
      AppCard(
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Row(
              children: [
                Expanded(child: Text(s.patientName, style: Theme.of(context).textTheme.titleLarge)),
                ConsentStatusBadge(status: s.status),
              ],
            ),
            const SizedBox(height: 4),
            Text(ltr(s.number), style: TextStyle(color: AppColors.muted)),
            if (consent.procedures.isNotEmpty) ...[
              const SizedBox(height: 8),
              Text(
                [for (final p in consent.procedures) p.name(lang)].join('، '),
                style: TextStyle(color: AppColors.ink2, fontWeight: FontWeight.w600),
              ),
            ],
          ],
        ),
      ),
      SectionTitle(l10n.signReviewSignature, icon: LucideIcons.signature),
      AppCard(
        key: const Key('review-signature'),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Container(
              decoration: BoxDecoration(
                color: Colors.white,
                borderRadius: BorderRadius.circular(10),
                border: Border.all(color: AppColors.line),
              ),
              padding: const EdgeInsets.all(6),
              child: AspectRatio(aspectRatio: 2.2, child: _SignatureImage(url: evidence.signatureUrl)),
            ),
            const SizedBox(height: 10),
            Row(
              children: [
                Icon(LucideIcons.user, size: 16, color: BrandColors.primary),
                const SizedBox(width: 6),
                Expanded(
                  child: Text(
                    [
                      signatoryRoleLabel(l10n, signatory.role),
                      if (signatory.role == SignatoryRole.patient) s.patientName else ?signatory.fullName,
                      ?signatory.relation,
                      if (signatory.idLast4 != null) ltr('•••• ${signatory.idLast4}'),
                    ].join('  ·  '),
                    key: const Key('review-signatory'),
                    style: const TextStyle(fontWeight: FontWeight.w700),
                  ),
                ),
              ],
            ),
          ],
        ),
      ),
      SectionTitle(l10n.signReviewTimes, icon: LucideIcons.clock),
      AppCard(
        padding: EdgeInsets.zero,
        child: Column(
          children: [
            for (final (i, (icon, label, value, key)) in [
              (LucideIcons.bookOpenCheck, l10n.signReviewReadAt, time(evidence.reviewCompletedAt), 'review-read-at'),
              (LucideIcons.signature, l10n.signReviewSignedAt, time(evidence.signatureCapturedAt), 'review-signed-at'),
              (LucideIcons.badgeCheck, l10n.signReviewConfirmedAt, time(evidence.confirmedAt), 'review-confirmed-at'),
              (LucideIcons.gitCommitVertical, l10n.consentFieldRevision, '${evidence.revisionNo}', 'review-revision'),
              (LucideIcons.hash, l10n.signReviewHash, ltr(shortHash(evidence.documentSha256)), 'review-hash'),
            ].indexed) ...[
              if (i > 0) Divider(height: 1, color: AppColors.line),
              Padding(
                key: Key(key),
                padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 11),
                child: Row(
                  children: [
                    Icon(icon, size: 18, color: BrandColors.primary),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Text(label, style: TextStyle(color: AppColors.muted, fontSize: 13.5)),
                    ),
                    Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                  ],
                ),
              ),
            ],
          ],
        ),
      ),
      const SizedBox(height: 10),
      Text(l10n.finalReviewTimesNote(ClinicTime.offsetLabel(zone)), style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
      _ReviewWitnesses(consentId: consent.id, witnesses: evidence.witnesses, timezone: zone, editable: witnessesEditable),
      SectionTitle(l10n.finalReviewDocument, icon: LucideIcons.fileText),
    ];
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 860),
        child: KeyedSubtree(
          key: const Key('doctor-review'),
          child: switch (document) {
            // The text follows the review, in one scroll.
            AsyncValue(value: final d?, isLoading: false) => ConsentDocumentView(document: d, showEditBadges: false, leading: review),
            AsyncValue(:final error?, isLoading: false) => ListView(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
              children: [
                ...review,
                StateMessage(
                  key: const Key('review-document-error'),
                  icon: LucideIcons.triangleAlert,
                  color: AppColors.amber600,
                  title: lifecycleErrorMessage(l10n, error),
                  action: OutlinedButton(onPressed: onRetryDocument, child: Text(l10n.retry)),
                ),
              ],
            ),
            _ => ListView(
              padding: const EdgeInsets.fromLTRB(14, 10, 14, 24),
              children: [
                ...review,
                const Padding(
                  padding: EdgeInsets.all(24),
                  child: Center(child: CircularProgressIndicator()),
                ),
              ],
            ),
          },
        ),
      ),
    );
  }
}

/// The optional witnesses (§11.1) while the doctor reviews: the list with each drawing, «إضافة شاهد» (up to two) and a
/// delete button per witness. Both are for the clinic side; the server checks the grant.
class _ReviewWitnesses extends ConsumerStatefulWidget {
  const _ReviewWitnesses({required this.consentId, required this.witnesses, required this.timezone, required this.editable});

  final String consentId;
  final List<WitnessEvidence> witnesses;
  final String timezone;
  final bool editable;

  @override
  ConsumerState<_ReviewWitnesses> createState() => _ReviewWitnessesState();
}

class _ReviewWitnessesState extends ConsumerState<_ReviewWitnesses> {
  String? _removing;

  void _refresh() => ref.invalidate(signingEvidenceProvider(widget.consentId));

  Future<void> _add() async {
    final l10n = AppLocalizations.of(context);
    final added = await WitnessCapturePage.open(context, widget.consentId);
    if (added == null || !mounted) return;
    _refresh();
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.witnessAdded)));
  }

  Future<void> _remove(ConsentWitness witness) async {
    final l10n = AppLocalizations.of(context);
    final sure = await showDialog<bool>(
      context: context,
      builder: (context) => AlertDialog(
        key: const Key('witness-remove-dialog'),
        icon: const Icon(LucideIcons.userRoundX),
        title: Text(l10n.witnessRemoveTitle),
        content: Text('${witness.fullName}\n\n${l10n.witnessRemoveBody}'),
        actions: [
          TextButton(onPressed: () => Navigator.of(context).pop(false), child: Text(l10n.signCancel)),
          FilledButton(
            key: const Key('witness-remove-confirm'),
            style: FilledButton.styleFrom(backgroundColor: AppColors.red600),
            onPressed: () => Navigator.of(context).pop(true),
            child: Text(l10n.witnessRemove),
          ),
        ],
      ),
    );
    if (sure != true || !mounted) return;
    setState(() => _removing = witness.id);
    try {
      await ref.read(signingRepositoryProvider).removeWitness(widget.consentId, witness.id);
      if (!mounted) return;
      _refresh();
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(l10n.witnessRemoved)));
    } on Object catch (e) {
      if (!mounted) return;
      final message = e is ApiError && e.code == 'invalid_state' ? l10n.witnessErrorState : signingErrorMessage(l10n, e);
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(message)));
    } finally {
      if (mounted) setState(() => _removing = null);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final count = widget.witnesses.length;
    final canAdd = widget.editable && count < SigningRepository.maxWitnesses && _removing == null;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        SectionTitle(
          l10n.witnessSectionTitle,
          icon: LucideIcons.usersRound,
          trailing: Text(
            l10n.witnessCount(count, SigningRepository.maxWitnesses),
            key: const Key('witness-count'),
            style: TextStyle(color: AppColors.muted, fontWeight: FontWeight.w700, fontSize: 12.5),
          ),
        ),
        WitnessesCard(
          entries: [for (final w in widget.witnesses) WitnessEntry(witness: w.witness, signatureUrl: w.signatureUrl)],
          timezone: widget.timezone,
          emptyText: l10n.witnessNone,
          onRemove: widget.editable ? _remove : null,
          removing: _removing,
          footer: Padding(
            padding: const EdgeInsets.fromLTRB(14, 8, 14, 14),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(l10n.witnessSectionHint, style: TextStyle(color: AppColors.muted, fontSize: 12.5, height: 1.45)),
                if (widget.editable && count < SigningRepository.maxWitnesses) ...[
                  const SizedBox(height: 10),
                  Align(
                    alignment: AlignmentDirectional.centerStart,
                    child: OutlinedButton.icon(
                      key: const Key('witness-add'),
                      onPressed: canAdd ? _add : null,
                      icon: const Icon(LucideIcons.userRoundPlus, size: 18),
                      label: Text(l10n.witnessAdd),
                    ),
                  ),
                ],
              ],
            ),
          ),
        ),
      ],
    );
  }
}

/// The signature from its 5-minute link (the fake serves a `data:` URI).
class _SignatureImage extends StatelessWidget {
  const _SignatureImage({required this.url});

  final String? url;

  @override
  Widget build(BuildContext context) {
    final u = url;
    final missing = Center(
      child: Text(AppLocalizations.of(context).signReviewNoSignature, style: TextStyle(color: AppColors.muted)),
    );
    if (u == null) return missing;
    if (u.startsWith('data:')) {
      final data = UriData.parse(u);
      return Image.memory(data.contentAsBytes(), key: const Key('review-signature-image'), fit: BoxFit.contain);
    }
    return Image.network(u, key: const Key('review-signature-image'), fit: BoxFit.contain, errorBuilder: (_, _, _) => missing);
  }
}
