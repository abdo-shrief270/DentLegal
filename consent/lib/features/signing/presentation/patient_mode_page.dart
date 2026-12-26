import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../core/widgets/state_message.dart';
import '../../../l10n/app_localizations.dart';
import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_errors.dart';
import '../../consents/presentation/consent_providers.dart';
import '../../consents/presentation/consent_routes.dart';
import '../../consents/presentation/widgets/consent_document_view.dart';
import '../domain/signing_models.dart';
import 'patient_mode_controller.dart';
import 'signing_errors.dart';
import 'signing_providers.dart';
import 'widgets/signatory_form.dart';
import 'widgets/signature_capture.dart';

/// Screens at least this wide (an iPad in landscape) put the text and the pad side by side.
const double signingWideBreakpoint = 900;

/// The signatory reads, signs and is thanked in Arabic only, whatever the app's language.
const Locale patientLocale = Locale('ar');

/// Patient mode (plan §8.2, contract §11): a full-screen route with no way to other records. Staff choose the
/// signatory, then hand the device over; from then on, leaving needs the staff app lock. Screenshots are blocked.
class PatientModePage extends ConsumerStatefulWidget {
  const PatientModePage({super.key, required this.consentId});

  final String consentId;

  @override
  ConsumerState<PatientModePage> createState() => _PatientModePageState();
}

class _PatientModePageState extends ConsumerState<PatientModePage> {
  bool _verifying = false;

  String get _id => widget.consentId;

  /// Asks for the staff lock, then leaves patient mode for [location]. Leaving before the patient confirmed (while
  /// reading or signing, or after the session was interrupted) cancels the session (§12.1): the record goes back to
  /// draft and any temporary signature is deleted. A session that already moved on (`invalid_transition`) is left as
  /// it is; any other failure is said on the record's page, which offers the cancellation again.
  Future<void> _leave(String location) async {
    if (_verifying) return;
    setState(() => _verifying = true);
    final ok = await ref.read(staffVerifierProvider).verify(context);
    if (!mounted) return;
    if (!ok) {
      setState(() => _verifying = false);
      return;
    }
    final step = ref.read(patientModeProvider(_id)).step;
    if (step == PatientStep.reading || step == PatientStep.signing || step == PatientStep.interrupted) {
      try {
        await ref.read(signingRepositoryProvider).cancelSession(_id);
      } on ApiError catch (e) {
        if (mounted && e.code != 'invalid_transition') {
          ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).finalCancelSessionFailed)));
        }
      } on Object {
        if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(AppLocalizations.of(context).finalCancelSessionFailed)));
      }
      if (!mounted) return;
    }
    setState(() => _verifying = false);
    ref
      ..invalidate(consentDetailProvider(_id))
      ..invalidate(consentListProvider);
    context.go(location);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(patientModeProvider(_id));
    // Choosing the signatory is the clinic's step, in the app's language; from the hand-over on, Arabic only.
    final locale = state.step == PatientStep.signatory ? Localizations.localeOf(context) : patientLocale;
    return Localizations.override(
      context: context,
      locale: locale,
      child: Builder(builder: (context) => _build(context, state)),
    );
  }

  Widget _build(BuildContext context, PatientModeState state) {
    final l10n = AppLocalizations.of(context);
    final notifier = ref.read(patientModeProvider(_id).notifier);
    final title = switch (state.step) {
      PatientStep.signatory => l10n.signSignatoryAppBar,
      _ => l10n.signPatientModeTitle,
    };
    return PopScope(
      canPop: false,
      onPopInvokedWithResult: (didPop, _) {
        if (didPop) return;
        if (state.locked) {
          _leave(ConsentRoutes.detail(_id));
        } else {
          context.go(ConsentRoutes.preview(_id));
        }
      },
      child: ScreenGuard(
        child: Scaffold(
          appBar: AppBar(
            automaticallyImplyLeading: false,
            title: Text(title),
            leading: state.locked
                ? null
                : IconButton(
                    key: const Key('patient-mode-cancel'),
                    tooltip: l10n.signCancel,
                    onPressed: state.busy ? null : () => context.go(ConsentRoutes.preview(_id)),
                    icon: const Icon(LucideIcons.x),
                  ),
            actions: [
              if (state.locked && state.step != PatientStep.handBack && state.step != PatientStep.declined && state.step != PatientStep.interrupted)
                IconButton(
                  key: const Key('patient-mode-exit'),
                  tooltip: l10n.signStaffExit,
                  onPressed: _verifying ? null : () => _leave(ConsentRoutes.detail(_id)),
                  icon: const Icon(LucideIcons.lockKeyhole),
                ),
            ],
          ),
          body: SafeArea(
            child: switch (state.step) {
              PatientStep.signatory => _SignatoryStep(consentId: _id, state: state, onStart: notifier.present),
              PatientStep.reading => _ReadingStep(state: state, notifier: notifier),
              PatientStep.signing => _SigningStep(state: state, notifier: notifier),
              PatientStep.handBack => _HandBack(
                key: const Key('patient-handback'),
                icon: LucideIcons.circleCheckBig,
                color: AppColors.green600,
                title: l10n.signHandBackTitle,
                body: l10n.signHandBackBody,
                button: l10n.signHandBackButton,
                busy: _verifying,
                onContinue: () => _leave(ConsentRoutes.review(_id)),
              ),
              PatientStep.declined => _HandBack(
                key: const Key('patient-declined'),
                icon: LucideIcons.circleSlash,
                color: AppColors.amber600,
                title: l10n.signDeclinedTitle,
                body: l10n.signDeclinedBody,
                button: l10n.signHandBackStaffButton,
                busy: _verifying,
                onContinue: () => _leave(ConsentRoutes.detail(_id)),
              ),
              PatientStep.interrupted => _HandBack(
                key: const Key('patient-interrupted'),
                icon: LucideIcons.triangleAlert,
                color: AppColors.red600,
                title: l10n.signInterruptedTitle,
                body: state.error == null ? l10n.signInterruptedBody : signingErrorMessage(l10n, state.error!),
                button: l10n.signHandBackStaffButton,
                busy: _verifying,
                onContinue: () => _leave(ConsentRoutes.detail(_id)),
              ),
            },
          ),
        ),
      ),
    );
  }
}

class _SignatoryStep extends ConsumerWidget {
  const _SignatoryStep({required this.consentId, required this.state, required this.onStart});

  final String consentId;
  final PatientModeState state;
  final ValueChanged<SignatoryInput> onStart;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final consent = ref.watch(consentDetailProvider(consentId));
    return switch (consent) {
      AsyncValue(value: final c?, isLoading: false) => Center(
        child: ConstrainedBox(
          constraints: const BoxConstraints(maxWidth: 560),
          child: SignatoryForm(
            patientName: c.summary.patientName,
            isMinor: c.isMinor,
            busy: state.busy,
            error: state.error == null ? null : signingErrorMessage(l10n, state.error!),
            onStart: onStart,
          ),
        ),
      ),
      AsyncValue(:final error?, isLoading: false) => StateMessage(
        icon: LucideIcons.triangleAlert,
        color: AppColors.amber600,
        title: consentErrorMessage(l10n, error),
        action: OutlinedButton(onPressed: () => ref.invalidate(consentDetailProvider(consentId)), child: Text(l10n.retry)),
      ),
      _ => const Center(child: CircularProgressIndicator()),
    };
  }
}

/// The whole document, as the clinic composed it (without the clinic's editing badges). «متابعة» unlocks once the
/// text was scrolled to the end, and records `review-complete`.
class _ReadingStep extends StatelessWidget {
  const _ReadingStep({required this.state, required this.notifier});

  final PatientModeState state;
  final PatientMode notifier;

  /// Notifications can arrive during layout; the state changes just after it.
  bool _onMetrics(ScrollMetrics m) {
    if (!state.reachedEnd && m.axis == Axis.vertical && m.extentAfter <= 48) Future.microtask(notifier.reachedEnd);
    return false;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Column(
      children: [
        _Banner(icon: LucideIcons.bookOpenCheck, text: state.reachedEnd ? l10n.signReadingDone : l10n.signReadingIntro, done: state.reachedEnd),
        Expanded(
          child: NotificationListener<ScrollMetricsNotification>(
            onNotification: (n) => n.depth == 0 && _onMetrics(n.metrics),
            child: NotificationListener<ScrollNotification>(
              onNotification: (n) => n.depth == 0 && _onMetrics(n.metrics),
              child: Center(
                child: ConstrainedBox(
                  constraints: const BoxConstraints(maxWidth: 980),
                  child: _Document(document: state.document!, trailing: const [_EndOfText()]),
                ),
              ),
            ),
          ),
        ),
        _BottomBar(
          children: [
            if (state.error != null) _ErrorText(error: state.error!),
            Row(
              children: [
                _DeclineButton(state: state, notifier: notifier),
                const SizedBox(width: 10),
                Expanded(
                  child: FilledButton.icon(
                    key: const Key('reading-continue'),
                    onPressed: state.reachedEnd && !state.busy ? notifier.finishReading : null,
                    style: FilledButton.styleFrom(backgroundColor: BrandColors.primary, minimumSize: const Size.fromHeight(48)),
                    icon: state.busy
                        ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                        : Icon(state.reachedEnd ? LucideIcons.signature : LucideIcons.chevronsDown, size: 18),
                    label: Text(state.reachedEnd ? l10n.signReadingContinue : l10n.signReadingScroll, overflow: TextOverflow.ellipsis),
                  ),
                ),
              ],
            ),
          ],
        ),
      ],
    );
  }
}

class _Document extends StatelessWidget {
  const _Document({required this.document, this.trailing = const []});

  final ConsentDocument document;
  final List<Widget> trailing;

  @override
  Widget build(BuildContext context) {
    final view = ConsentDocumentView(document: document, showEditBadges: false, arabicOnly: true, trailing: trailing);
    if (!document.isDraft) return view;
    return Stack(
      children: [
        view,
        const Positioned.fill(child: DraftWatermark(arabicOnly: true)),
      ],
    );
  }
}

class _EndOfText extends StatelessWidget {
  const _EndOfText();

  @override
  Widget build(BuildContext context) => Padding(
    key: const Key('reading-end'),
    padding: const EdgeInsets.symmetric(vertical: 8),
    child: Row(
      children: [
        Expanded(child: Divider(color: AppColors.line)),
        Padding(
          padding: const EdgeInsets.symmetric(horizontal: 10),
          child: Text(AppLocalizations.of(context).signEndOfText, style: TextStyle(color: AppColors.faint, fontSize: 12)),
        ),
        Expanded(child: Divider(color: AppColors.line)),
      ],
    ),
  );
}

/// The signature, the unticked confirmation box and «تأكيد الموافقة». On an iPad in landscape the text stays on one
/// side and the pad is on the other.
class _SigningStep extends StatelessWidget {
  const _SigningStep({required this.state, required this.notifier});

  final PatientModeState state;
  final PatientMode notifier;

  @override
  Widget build(BuildContext context) => LayoutBuilder(builder: (context, box) => _build(context, wide: box.maxWidth >= signingWideBreakpoint));

  Widget _build(BuildContext context, {required bool wide}) {
    final panel = <Widget>[
      _Summary(document: state.document!, session: state.session),
      const SizedBox(height: 14),
      SignatureCapture(
        key: const Key('signature-capture'),
        accepted: state.signatureAccepted,
        busy: state.busy,
        padHeight: wide ? 260 : 220,
        onConfirm: notifier.uploadSignature,
        onRedraw: notifier.redraw,
      ),
      if (state.error != null) ...[const SizedBox(height: 8), _ErrorText(error: state.error!)],
      const SizedBox(height: 14),
      _ConfirmBox(state: state, notifier: notifier),
    ];
    if (!wide) {
      return Column(
        children: [
          Expanded(
            child: SingleChildScrollView(
              key: const Key('signing-panel'),
              padding: const EdgeInsets.fromLTRB(16, 12, 16, 16),
              child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: panel),
            ),
          ),
          _BottomBar(
            children: [_Actions(state: state, notifier: notifier)],
          ),
        ],
      );
    }
    return Row(
      key: const Key('signing-wide'),
      children: [
        Expanded(child: _Document(document: state.document!)),
        VerticalDivider(width: 1, color: AppColors.line),
        SizedBox(
          width: 460,
          child: Column(
            children: [
              Expanded(
                child: SingleChildScrollView(
                  key: const Key('signing-panel'),
                  padding: const EdgeInsets.fromLTRB(18, 14, 18, 16),
                  child: Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: panel),
                ),
              ),
              _BottomBar(
                children: [_Actions(state: state, notifier: notifier)],
              ),
            ],
          ),
        ),
      ],
    );
  }
}

/// Who and what is being signed, in Arabic: the patient (masked), doctor, clinic, procedures, and the guardian or representative.
class _Summary extends StatelessWidget {
  const _Summary({required this.document, required this.session});

  final ConsentDocument document;
  final SigningSession? session;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final h = document.header;
    final signatory = session?.signatory;
    Widget row(IconData icon, String label, String value, {Key? key}) => Padding(
      key: key,
      padding: const EdgeInsets.symmetric(vertical: 4),
      child: Row(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Icon(icon, size: 16, color: BrandColors.primary),
          const SizedBox(width: 8),
          SizedBox(
            width: 92,
            child: Text(label, style: TextStyle(color: AppColors.muted, fontSize: 13)),
          ),
          Expanded(
            child: Text(value, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
          ),
        ],
      ),
    );
    final patientExtra = patientDetails(l10n, h).join('  ·  ');
    return AppCard(
      key: const Key('signing-summary'),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(h.titleAr, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 16)),
          const SizedBox(height: 6),
          row(LucideIcons.user, l10n.consentHeaderPatient, patientExtra.isEmpty ? h.patientName : '${h.patientName}\n$patientExtra'),
          row(LucideIcons.stethoscope, l10n.consentHeaderDoctor, h.doctorName),
          row(LucideIcons.building2, l10n.signSummaryClinic, h.clinicNameAr),
          if (h.procedures.isNotEmpty) row(LucideIcons.clipboardList, l10n.consentHeaderProcedures, [for (final p in h.procedures) p.nameAr].join('، ')),
          if (signatory != null && signatory.role != SignatoryRole.patient)
            row(
              LucideIcons.users,
              signatoryRoleLabel(l10n, signatory.role),
              [
                signatory.fullName ?? '',
                if (signatory.relation != null) signatory.relation!,
                if (signatory.idLast4 != null) ltr('•••• ${signatory.idLast4}'),
              ].join('  ·  '),
              key: const Key('signing-summary-signatory'),
            ),
        ],
      ),
    );
  }
}

String signatoryRoleLabel(AppLocalizations l10n, SignatoryRole role) => switch (role) {
  SignatoryRole.patient => l10n.signRolePatient,
  SignatoryRole.guardian => l10n.signRoleGuardian,
  SignatoryRole.representative => l10n.signRoleRepresentative,
};

/// «قرأت نص الإقرار المعروض وأوافق عليه»: unticked at first, and only once the signature is accepted.
class _ConfirmBox extends StatelessWidget {
  const _ConfirmBox({required this.state, required this.notifier});

  final PatientModeState state;
  final PatientMode notifier;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final enabled = state.signatureAccepted && !state.busy;
    return AppCard(
      padding: const EdgeInsets.symmetric(horizontal: 4, vertical: 4),
      color: state.agreed ? AppColors.green50 : AppColors.surface,
      borderColor: state.agreed ? AppColors.green600 : AppColors.line,
      child: CheckboxListTile(
        key: const Key('signing-agree'),
        value: state.agreed,
        onChanged: enabled ? (v) => notifier.setAgreed(v ?? false) : null,
        controlAffinity: ListTileControlAffinity.leading,
        contentPadding: const EdgeInsets.symmetric(horizontal: 8),
        title: Text(l10n.signAgreeLabel, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 15)),
        subtitle: state.signatureAccepted ? null : Text(l10n.signAgreeAfterSignature, style: TextStyle(fontSize: 12, color: AppColors.muted)),
      ),
    );
  }
}

class _Actions extends StatelessWidget {
  const _Actions({required this.state, required this.notifier});

  final PatientModeState state;
  final PatientMode notifier;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final confirm = FilledButton.icon(
      key: const Key('signing-confirm'),
      onPressed: state.canConfirm ? notifier.confirm : null,
      style: FilledButton.styleFrom(backgroundColor: AppColors.green600, minimumSize: const Size.fromHeight(50)),
      icon: state.busy && state.signatureAccepted
          ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : const Icon(LucideIcons.badgeCheck, size: 20),
      label: Text(l10n.signConfirmConsent, overflow: TextOverflow.ellipsis),
    );
    return LayoutBuilder(
      builder: (context, constraints) {
        // On a phone the label needs the full width: stack confirm above decline.
        if (constraints.maxWidth < 430) {
          return Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              confirm,
              const SizedBox(height: 8),
              _DeclineButton(state: state, notifier: notifier),
            ],
          );
        }
        return Row(
          children: [
            _DeclineButton(state: state, notifier: notifier),
            const SizedBox(width: 10),
            Expanded(child: confirm),
          ],
        );
      },
    );
  }
}

class _DeclineButton extends StatelessWidget {
  const _DeclineButton({required this.state, required this.notifier});

  final PatientModeState state;
  final PatientMode notifier;

  Future<void> _decline(BuildContext context) async {
    // The dialog sits above patient mode's language override: it takes the same language.
    final locale = Localizations.localeOf(context);
    final reason = await showDialog<(DeclineReason?,)>(
      context: context,
      builder: (dialogContext) => Localizations.override(context: dialogContext, locale: locale, child: const _DeclineDialog()),
    );
    if (reason == null) return;
    await notifier.decline(reason.$1);
  }

  @override
  Widget build(BuildContext context) => OutlinedButton.icon(
    key: const Key('patient-decline'),
    onPressed: state.busy ? null : () => _decline(context),
    style: OutlinedButton.styleFrom(
      foregroundColor: AppColors.red600,
      side: BorderSide(color: AppColors.redLine),
      minimumSize: const Size(0, 48),
    ),
    icon: const Icon(LucideIcons.thumbsDown, size: 18),
    label: Text(AppLocalizations.of(context).signDecline),
  );
}

/// «لا أوافق» with an optional reason. Pops a record with the reason (null: none), or null when cancelled.
class _DeclineDialog extends StatefulWidget {
  const _DeclineDialog();

  @override
  State<_DeclineDialog> createState() => _DeclineDialogState();
}

class _DeclineDialogState extends State<_DeclineDialog> {
  DeclineReason? _reason;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AlertDialog(
      key: const Key('decline-dialog'),
      title: Text(l10n.signDeclineTitle),
      content: SingleChildScrollView(
        child: Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Text(l10n.signDeclineBody),
            const SizedBox(height: 8),
            for (final (reason, label) in [
              (DeclineReason.notReady, l10n.signDeclineNotReady),
              (DeclineReason.wantsTime, l10n.signDeclineWantsTime),
              (DeclineReason.other, l10n.signDeclineOther),
            ])
              CheckboxListTile(
                key: Key('decline-reason-${reason.code}'),
                value: _reason == reason,
                onChanged: (v) => setState(() => _reason = v ?? false ? reason : null),
                title: Text(label),
                controlAffinity: ListTileControlAffinity.leading,
                contentPadding: EdgeInsets.zero,
                dense: true,
              ),
          ],
        ),
      ),
      actions: [
        TextButton(onPressed: () => Navigator.of(context).pop(), child: Text(l10n.signBack)),
        FilledButton(
          key: const Key('decline-submit'),
          style: FilledButton.styleFrom(backgroundColor: AppColors.red600),
          onPressed: () => Navigator.of(context).pop((_reason,)),
          child: Text(l10n.signDeclineSubmit),
        ),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({required this.icon, required this.text, this.done = false});

  final IconData icon;
  final String text;
  final bool done;

  @override
  Widget build(BuildContext context) => Container(
    width: double.infinity,
    color: done ? AppColors.green50 : BrandColors.soft,
    padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 10),
    child: Row(
      children: [
        Icon(done ? LucideIcons.check : icon, size: 18, color: done ? AppColors.green600 : BrandColors.primary),
        const SizedBox(width: 8),
        Expanded(
          child: Text(
            text,
            key: const Key('reading-banner'),
            style: TextStyle(fontSize: 13.5, color: AppColors.ink2, fontWeight: FontWeight.w600),
          ),
        ),
      ],
    ),
  );
}

class _BottomBar extends StatelessWidget {
  const _BottomBar({required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Material(
    color: AppColors.surface,
    elevation: 6,
    child: Padding(
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.stretch, children: children),
    ),
  );
}

class _ErrorText extends StatelessWidget {
  const _ErrorText({required this.error});

  final Object error;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: Text(
      signingErrorMessage(AppLocalizations.of(context), error),
      key: const Key('patient-mode-error'),
      style: TextStyle(color: AppColors.red600, fontWeight: FontWeight.w600, fontSize: 13),
    ),
  );
}

/// The end of the session: hand the device back. The button is for the clinic user, behind their lock.
class _HandBack extends StatelessWidget {
  const _HandBack({
    super.key,
    required this.icon,
    required this.color,
    required this.title,
    required this.body,
    required this.button,
    required this.busy,
    required this.onContinue,
  });

  final IconData icon;
  final Color color;
  final String title;
  final String body;
  final String button;
  final bool busy;
  final VoidCallback onContinue;

  @override
  Widget build(BuildContext context) => Center(
    child: SingleChildScrollView(
      padding: const EdgeInsets.all(28),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 460),
        child: Column(
          mainAxisSize: MainAxisSize.min,
          children: [
            CircleAvatar(
              radius: 40,
              backgroundColor: color.withValues(alpha: 0.12),
              child: Icon(icon, size: 40, color: color),
            ),
            const SizedBox(height: 18),
            Text(
              title,
              textAlign: TextAlign.center,
              style: Theme.of(context).textTheme.headlineSmall?.copyWith(fontWeight: FontWeight.w800),
            ),
            const SizedBox(height: 10),
            Text(
              body,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.ink2, fontSize: 15.5, height: 1.5),
            ),
            const SizedBox(height: 28),
            AppCard(
              color: AppColors.bg2,
              child: Row(
                children: [
                  Icon(LucideIcons.tabletSmartphone, color: AppColors.muted),
                  const SizedBox(width: 10),
                  Expanded(
                    child: Text(AppLocalizations.of(context).signHandBackDevice, style: TextStyle(color: AppColors.muted, fontSize: 13)),
                  ),
                ],
              ),
            ),
            const SizedBox(height: 16),
            FilledButton.icon(
              key: const Key('handback-continue'),
              onPressed: busy ? null : onContinue,
              style: FilledButton.styleFrom(backgroundColor: BrandColors.primary, minimumSize: const Size.fromHeight(50)),
              icon: const Icon(LucideIcons.lockKeyhole, size: 18),
              label: Text(button),
            ),
          ],
        ),
      ),
    ),
  );
}
