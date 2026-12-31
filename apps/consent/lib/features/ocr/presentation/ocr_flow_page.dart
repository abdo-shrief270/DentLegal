import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/l10n/access_errors.dart';
import '../../../core/theme/consent_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../patients/domain/patient.dart';
import '../../patients/presentation/patient_providers.dart';
import '../../patients/presentation/widgets/duplicate_review.dart';
import '../../patients/presentation/widgets/patient_identity_form.dart';
import '../data/sheet_picker.dart';
import '../domain/image_prep.dart';
import '../domain/ocr_models.dart';
import '../domain/ocr_poller.dart';
import 'ocr_providers.dart';
import 'widgets/sheet_boxes_view.dart';
import 'widgets/sheet_crop_editor.dart';

/// The identity step of a new consent (plan §7): photograph the examination sheet, crop it, let the server read the
/// five fields, review them beside the image, run the duplicate check, then create or link the patient and confirm
/// the reading. «Enter manually instead» is open throughout.
///
/// Returns the patient, the reading job (when the identity came from the sheet) and how the identity was
/// established; null when the user closes the flow. The single entry point for other features (the new-consent
/// wizard, the patients screen).
Future<IdentityResult?> captureIdentity(BuildContext context, {bool manual = false}) =>
    Navigator.of(context).push<IdentityResult>(MaterialPageRoute(fullscreenDialog: true, builder: (_) => OcrFlowPage(startManual: manual)));

/// The flow's one screen; its steps change in place. Screenshots are blocked throughout; images stay in memory.
class OcrFlowPage extends ConsumerStatefulWidget {
  const OcrFlowPage({super.key, this.startManual = false});

  final bool startManual;

  @override
  ConsumerState<OcrFlowPage> createState() => _OcrFlowPageState();
}

class _OcrFlowPageState extends ConsumerState<OcrFlowPage> {
  @override
  void initState() {
    super.initState();
    // A fresh duplicate check for this flow; then, when asked, straight to the manual form.
    Future.microtask(() {
      if (!mounted) return;
      ref.invalidate(addPatientFlowProvider);
      if (widget.startManual) _manual();
    });
  }

  void _manual() {
    ref.invalidate(addPatientFlowProvider);
    ref.read(ocrFlowProvider.notifier).manual();
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final step = ref.watch(ocrFlowProvider);
    final flow = ref.read(ocrFlowProvider.notifier);
    ref.listen(ocrFlowProvider, (_, next) {
      if (next is OcrDone) Navigator.of(context).pop(next.result);
    });
    final duplicate = ref.watch(addPatientFlowProvider.select((s) => s is AddPatientReview));

    final title = switch (step) {
      OcrReviewing() when duplicate => l10n.patientDuplicateCheckTitle,
      OcrManual() when duplicate => l10n.patientDuplicateCheckTitle,
      OcrReviewing() || OcrConfirming() => l10n.ocrReviewTitle,
      OcrManual() => l10n.ocrManualTitle,
      _ => l10n.ocrTitle,
    };

    final body = switch (step) {
      OcrChooseSource(:final error) => _SourceStep(error: error, onManual: _manual),
      OcrLoadingImage() || OcrDone() => const Center(child: CircularProgressIndicator()),
      OcrCropping() => _CropStep(key: ValueKey(step.working), step: step, onManual: _manual),
      OcrReading() => _ReadingStep(step: step, onManual: _manual),
      OcrReviewing() => _ReviewStep(key: ValueKey(step.job.id), upload: step.upload, job: step.job, onManual: _manual),
      OcrConfirming() => _ConfirmStep(step: step),
      OcrManual() => _ManualStep(onResolved: flow.resolved),
    };

    return ScreenGuard(
      child: Scaffold(
        appBar: AppBar(title: Text(title)),
        body: SafeArea(
          child: AnimatedSwitcher(
            duration: const Duration(milliseconds: 180),
            child: KeyedSubtree(key: ValueKey(step.runtimeType), child: body),
          ),
        ),
      ),
    );
  }
}

/// «Enter manually instead», on every step before the patient exists.
class _ManualButton extends StatelessWidget {
  const _ManualButton({required this.onManual});

  final VoidCallback onManual;

  @override
  Widget build(BuildContext context) => TextButton.icon(
    key: const Key('ocr-manual'),
    onPressed: onManual,
    icon: const Icon(LucideIcons.keyboard, size: 18),
    label: Text(AppLocalizations.of(context).ocrEnterManually),
  );
}

class _SourceStep extends ConsumerWidget {
  const _SourceStep({required this.error, required this.onManual});

  final SheetPickError? error;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final picker = ref.watch(sheetPickerProvider);
    final flow = ref.read(ocrFlowProvider.notifier);
    final message = switch (error) {
      SheetPickError.unreadable => l10n.ocrPickUnreadable,
      SheetPickError.tooLarge => l10n.ocrPickTooLarge,
      SheetPickError.failed => l10n.ocrPickFailed,
      null => null,
    };
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 480),
        child: ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
          children: [
            Center(
              child: CircleAvatar(
                radius: 38,
                backgroundColor: BrandColors.soft,
                child: Icon(LucideIcons.scanText, size: 34, color: BrandColors.primary),
              ),
            ),
            const SizedBox(height: 18),
            Text(l10n.ocrSourceTitle, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleLarge),
            const SizedBox(height: 8),
            Text(
              l10n.ocrSourceBody,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.muted, height: 1.6),
            ),
            const SizedBox(height: 10),
            Row(
              mainAxisAlignment: MainAxisAlignment.center,
              children: [
                Icon(LucideIcons.shieldCheck, size: 15, color: AppColors.green600),
                const SizedBox(width: 6),
                Flexible(
                  child: Text(l10n.ocrSourcePrivacy, style: TextStyle(color: AppColors.green600, fontSize: 12.5)),
                ),
              ],
            ),
            if (message != null) ...[const SizedBox(height: 16), _Banner(key: const Key('ocr-pick-error'), text: message)],
            const SizedBox(height: 22),
            for (final (i, source) in picker.sources.indexed) ...[
              if (i > 0) const SizedBox(height: 10),
              i == 0
                  ? FilledButton.icon(
                      key: Key('ocr-source-${source.name}'),
                      onPressed: () => flow.pick(source),
                      icon: Icon(_sourceIcon(source), size: 20),
                      label: Text(_sourceLabel(l10n, source)),
                    )
                  : OutlinedButton.icon(
                      key: Key('ocr-source-${source.name}'),
                      onPressed: () => flow.pick(source),
                      icon: Icon(_sourceIcon(source), size: 20),
                      label: Text(_sourceLabel(l10n, source)),
                    ),
            ],
            const SizedBox(height: 14),
            Text(
              l10n.ocrSourceTips,
              textAlign: TextAlign.center,
              style: TextStyle(color: AppColors.faint, fontSize: 12.5, height: 1.5),
            ),
            const SizedBox(height: 10),
            _ManualButton(onManual: onManual),
          ],
        ),
      ),
    );
  }

  static IconData _sourceIcon(SheetSource s) => switch (s) {
    SheetSource.camera => LucideIcons.camera,
    SheetSource.gallery => LucideIcons.images,
    SheetSource.file => LucideIcons.imageUp,
  };

  static String _sourceLabel(AppLocalizations l10n, SheetSource s) => switch (s) {
    SheetSource.camera => l10n.ocrSourceCamera,
    SheetSource.gallery => l10n.ocrSourceGallery,
    SheetSource.file => l10n.ocrSourceFile,
  };
}

class _CropStep extends ConsumerStatefulWidget {
  const _CropStep({super.key, required this.step, required this.onManual});

  final OcrCropping step;
  final VoidCallback onManual;

  @override
  ConsumerState<_CropStep> createState() => _CropStepState();
}

class _CropStepState extends ConsumerState<_CropStep> {
  int _turns = 0;
  NormBox _crop = const NormBox(0, 0, 1, 1);
  bool _enhance = false;
  SheetImage? _preview;
  bool _previewing = false;

  SheetImage get _working => widget.step.working;

  Future<void> _toggleEnhance(bool on) async {
    setState(() => _enhance = on);
    if (!on || _preview != null || _previewing) return;
    setState(() => _previewing = true);
    try {
      final preview = await ref.read(sheetImageProcessorProvider).enhancedPreview(_working.bytes);
      if (mounted) setState(() => _preview = preview);
    } on Object {
      // The preview is a convenience; the upload still applies the enhancement.
    } finally {
      if (mounted) setState(() => _previewing = false);
    }
  }

  void _rotate(int by) => setState(() {
    // Keep the same part of the sheet framed: turn the crop with the image.
    _crop = by > 0 ? _rotateCrop(_crop, 1) : _rotateCrop(_crop, 3);
    _turns = (_turns + by) % 4;
  });

  static NormBox _rotateCrop(NormBox b, int turns) {
    var r = b;
    for (var i = 0; i < turns; i++) {
      r = NormBox(1 - r.y - r.h, r.x, r.h, r.w);
    }
    return r;
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final flow = ref.read(ocrFlowProvider.notifier);
    final busy = widget.step.busy;
    final shown = _enhance && _preview != null ? _preview!.bytes : _working.bytes;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 6, 18, 8),
          child: Text(l10n.ocrCropHint, style: TextStyle(color: AppColors.muted, fontSize: 13)),
        ),
        Expanded(
          child: Container(
            key: const Key('ocr-crop'),
            color: AppColors.navy950,
            child: Stack(
              children: [
                Positioned.fill(
                  child: SheetCropEditor(
                    bytes: shown,
                    imageSize: Size(_working.width.toDouble(), _working.height.toDouble()),
                    quarterTurns: _turns,
                    crop: _crop,
                    onCrop: busy ? (_) {} : (c) => setState(() => _crop = c),
                  ),
                ),
                if (_previewing || busy) const Center(child: CircularProgressIndicator(color: Colors.white)),
              ],
            ),
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(12, 8, 12, 0),
          child: Wrap(
            alignment: WrapAlignment.center,
            crossAxisAlignment: WrapCrossAlignment.center,
            spacing: 4,
            runSpacing: 4,
            children: [
              IconButton(
                key: const Key('ocr-rotate-left'),
                tooltip: l10n.ocrRotateLeft,
                onPressed: busy ? null : () => _rotate(-1),
                icon: const Icon(LucideIcons.rotateCcw),
              ),
              IconButton(
                key: const Key('ocr-rotate-right'),
                tooltip: l10n.ocrRotateRight,
                onPressed: busy ? null : () => _rotate(1),
                icon: const Icon(LucideIcons.rotateCw),
              ),
              IconButton(
                key: const Key('ocr-crop-reset'),
                tooltip: l10n.ocrCropReset,
                onPressed: busy ? null : () => setState(() => _crop = const NormBox(0, 0, 1, 1)),
                icon: const Icon(LucideIcons.undo2),
              ),
              const SizedBox(width: 6),
              FilterChip(
                key: const Key('ocr-enhance'),
                avatar: const Icon(LucideIcons.wandSparkles, size: 16),
                label: Text(l10n.ocrEnhance),
                selected: _enhance,
                onSelected: busy ? null : _toggleEnhance,
              ),
            ],
          ),
        ),
        Padding(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 4),
          child: FilledButton.icon(
            key: const Key('ocr-crop-continue'),
            onPressed: busy ? null : () => flow.upload(SheetEdit(quarterTurns: _turns, crop: _crop, enhance: _enhance)),
            icon: const Icon(LucideIcons.scanSearch, size: 20),
            label: Text(l10n.ocrReadSheet),
          ),
        ),
        Wrap(
          alignment: WrapAlignment.center,
          children: [
            TextButton.icon(
              key: const Key('ocr-retake'),
              onPressed: busy ? null : flow.retake,
              icon: const Icon(LucideIcons.camera, size: 18),
              label: Text(l10n.ocrRetake),
            ),
            _ManualButton(onManual: widget.onManual),
          ],
        ),
        const SizedBox(height: 6),
      ],
    );
  }
}

class _ReadingStep extends ConsumerWidget {
  const _ReadingStep({required this.step, required this.onManual});

  final OcrReading step;
  final VoidCallback onManual;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final flow = ref.read(ocrFlowProvider.notifier);
    final progress = step.progress;
    final thumb = ClipRRect(
      borderRadius: BorderRadius.circular(12),
      child: Image.memory(step.upload.bytes, height: 170, fit: BoxFit.contain, gaplessPlayback: true),
    );

    if (progress is OcrProgressFailed) {
      final (title, body, icon) = switch (progress.failure) {
        OcrFailure.serviceUnavailable => (l10n.ocrFailedServiceTitle, l10n.ocrFailedServiceBody, LucideIcons.serverCrash),
        OcrFailure.unreadableImage => (l10n.ocrFailedUnreadableTitle, l10n.ocrFailedUnreadableBody, LucideIcons.imageOff),
        OcrFailure.expired => (l10n.ocrFailedExpiredTitle, l10n.ocrFailedExpiredBody, LucideIcons.timerOff),
        OcrFailure.timedOut => (l10n.ocrFailedTimeoutTitle, l10n.ocrFailedTimeoutBody, LucideIcons.clockAlert),
        OcrFailure.offline => (l10n.ocrFailedOfflineTitle, l10n.patientErrorOffline, LucideIcons.wifiOff),
        OcrFailure.other => (
          l10n.ocrFailedOtherTitle,
          progress.error == null ? l10n.errorUnexpected : errorMessage(l10n, progress.error!),
          LucideIcons.triangleAlert,
        ),
      };
      final retake = progress.failure == OcrFailure.unreadableImage;
      return _Centered(
        key: Key('ocr-failed-${progress.failure.name}'),
        children: [
          thumb,
          const SizedBox(height: 18),
          Icon(icon, size: 30, color: AppColors.amber600),
          const SizedBox(height: 10),
          Text(title, textAlign: TextAlign.center, style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          Text(
            body,
            textAlign: TextAlign.center,
            style: TextStyle(color: AppColors.muted, height: 1.5),
          ),
          const SizedBox(height: 20),
          if (retake)
            FilledButton.icon(key: const Key('ocr-retake'), onPressed: flow.retake, icon: const Icon(LucideIcons.camera, size: 18), label: Text(l10n.ocrRetake))
          else
            FilledButton.icon(
              key: const Key('ocr-retry'),
              onPressed: () => flow.read(step.upload),
              icon: const Icon(LucideIcons.refreshCw, size: 18),
              label: Text(l10n.ocrRetry),
            ),
          const SizedBox(height: 8),
          if (!retake) TextButton.icon(onPressed: flow.backToCrop, icon: const Icon(LucideIcons.crop, size: 18), label: Text(l10n.ocrBackToCrop)),
          _ManualButton(onManual: onManual),
        ],
      );
    }

    final waiting = progress is OcrWaiting ? progress : null;
    return _Centered(
      key: const Key('ocr-processing'),
      children: [
        thumb,
        const SizedBox(height: 22),
        _ProgressLine(done: waiting != null, active: waiting == null, label: l10n.ocrStepUpload),
        const SizedBox(height: 10),
        _ProgressLine(done: false, active: waiting != null, label: l10n.ocrStepRead),
        const SizedBox(height: 18),
        ClipRRect(borderRadius: BorderRadius.circular(4), child: const LinearProgressIndicator(minHeight: 5)),
        const SizedBox(height: 10),
        Text(
          waiting == null ? l10n.ocrUploading : l10n.ocrProcessing(waiting.elapsed.inSeconds),
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.muted),
        ),
        const SizedBox(height: 18),
        _ManualButton(onManual: onManual),
      ],
    );
  }
}

class _ProgressLine extends StatelessWidget {
  const _ProgressLine({required this.done, required this.active, required this.label});

  final bool done;
  final bool active;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    children: [
      SizedBox(
        width: 22,
        height: 22,
        child: done
            ? Icon(LucideIcons.circleCheck, color: AppColors.green600, size: 22)
            : active
            ? const Padding(padding: EdgeInsets.all(2), child: CircularProgressIndicator(strokeWidth: 2.4))
            : Icon(LucideIcons.circle, color: AppColors.faint, size: 22),
      ),
      const SizedBox(width: 10),
      Expanded(
        child: Text(
          label,
          style: TextStyle(color: done || active ? AppColors.ink : AppColors.faint, fontWeight: active ? FontWeight.w600 : null),
        ),
      ),
    ],
  );
}

class _Centered extends StatelessWidget {
  const _Centered({super.key, required this.children});

  final List<Widget> children;

  @override
  Widget build(BuildContext context) => Center(
    child: ConstrainedBox(
      constraints: const BoxConstraints(maxWidth: 440),
      child: ListView(
        shrinkWrap: true,
        padding: const EdgeInsets.fromLTRB(24, 16, 24, 24),
        children: [Column(crossAxisAlignment: CrossAxisAlignment.stretch, children: children)],
      ),
    ),
  );
}

/// The image with its source areas next to (tablet) or above (phone) the pre-filled form.
class _ReviewStep extends ConsumerWidget {
  const _ReviewStep({super.key, required this.upload, required this.job, required this.onManual});

  final SheetImage upload;
  final OcrJob job;
  final VoidCallback onManual;

  /// From this width the image and the form sit side by side.
  static const sideBySide = 720.0;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final flow = ref.read(ocrFlowProvider.notifier);
    final boxes = boxesOf(job);
    final size = Size(upload.width.toDouble(), upload.height.toDouble());
    void zoom(OcrField? f) => showSheetZoom(context, bytes: upload.bytes, imageSize: size, boxes: boxes, focus: f);

    final image = Container(
      decoration: BoxDecoration(color: AppColors.navy950, borderRadius: BorderRadius.circular(14)),
      clipBehavior: Clip.antiAlias,
      padding: const EdgeInsets.all(8),
      child: Stack(
        children: [
          Positioned.fill(
            child: SheetBoxesView(bytes: upload.bytes, imageSize: size, boxes: boxes, onTap: zoom),
          ),
          PositionedDirectional(
            bottom: 4,
            end: 4,
            child: IgnorePointer(
              child: Container(
                padding: const EdgeInsets.symmetric(horizontal: 8, vertical: 4),
                decoration: BoxDecoration(color: Colors.black54, borderRadius: BorderRadius.circular(20)),
                child: Row(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    const Icon(LucideIcons.zoomIn, size: 14, color: Colors.white),
                    const SizedBox(width: 4),
                    Text(l10n.ocrTapToZoom, style: const TextStyle(color: Colors.white, fontSize: 11.5)),
                  ],
                ),
              ),
            ),
          ),
        ],
      ),
    );

    final legend = Wrap(
      spacing: 14,
      runSpacing: 6,
      children: [
        _LegendDot(key: const Key('ocr-legend-read'), color: boxColor(context, BoxState.read), label: l10n.ocrLegendRead),
        _LegendDot(key: const Key('ocr-legend-uncertain'), color: boxColor(context, BoxState.uncertain), label: l10n.ocrLegendReview),
        _LegendDot(key: const Key('ocr-legend-unread'), color: boxColor(context, BoxState.unread), label: l10n.cr1LegendUnread),
      ],
    );

    final panel = _IdentityPanel(
      intro: l10n.ocrReviewIntro,
      initial: job.initialValues,
      uncertain: job.uncertainFields,
      unread: job.unreadFields,
      submitLabel: l10n.ocrReviewContinue,
      onResolved: flow.resolved,
      footer: _ManualButton(onManual: onManual),
    );

    return LayoutBuilder(
      builder: (context, constraints) {
        if (constraints.maxWidth >= sideBySide) {
          return Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      Expanded(child: image),
                      const SizedBox(height: 10),
                      legend,
                    ],
                  ),
                ),
                const SizedBox(width: 20),
                SizedBox(width: 400, child: SingleChildScrollView(child: panel)),
              ],
            ),
          );
        }
        return ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 28),
          children: [
            SizedBox(height: 280, child: image),
            const SizedBox(height: 10),
            legend,
            const SizedBox(height: 18),
            panel,
          ],
        );
      },
    );
  }
}

class _LegendDot extends StatelessWidget {
  const _LegendDot({super.key, required this.color, required this.label});

  final Color color;
  final String label;

  @override
  Widget build(BuildContext context) => Row(
    mainAxisSize: MainAxisSize.min,
    children: [
      Container(
        width: 12,
        height: 12,
        decoration: BoxDecoration(
          color: color.withValues(alpha: 0.18),
          border: Border.all(color: color, width: 2),
          borderRadius: BorderRadius.circular(3),
        ),
      ),
      const SizedBox(width: 6),
      Text(label, style: TextStyle(fontSize: 12.5, color: AppColors.ink2)),
    ],
  );
}

class _ManualStep extends StatelessWidget {
  const _ManualStep({required this.onResolved});

  final void Function(String patientId, NewPatient values) onResolved;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return Center(
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 520),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(18, 10, 18, 28),
          children: [_IdentityPanel(key: const Key('ocr-manual-form'), intro: l10n.patientAddIntro, onResolved: onResolved)],
        ),
      ),
    );
  }
}

/// The identity form, then the existing duplicate check and create-or-link flow of the patients feature
/// (`addPatientFlowProvider`). [onResolved] gets the patient created or linked and the values the user confirmed.
class _IdentityPanel extends ConsumerStatefulWidget {
  const _IdentityPanel({
    super.key,
    required this.intro,
    this.initial = const NewPatient(fullName: ''),
    this.uncertain = const {},
    this.unread = const {},
    this.submitLabel,
    required this.onResolved,
    this.footer,
  });

  final String intro;
  final NewPatient initial;
  final Set<PatientField> uncertain;
  final Set<PatientField> unread;
  final String? submitLabel;
  final void Function(String patientId, NewPatient values) onResolved;
  final Widget? footer;

  @override
  ConsumerState<_IdentityPanel> createState() => _IdentityPanelState();
}

class _IdentityPanelState extends ConsumerState<_IdentityPanel> {
  NewPatient? _submitted;

  void _submit(NewPatient values) {
    _submitted = values;
    ref.read(addPatientFlowProvider.notifier).submit(values);
  }

  @override
  Widget build(BuildContext context) {
    final state = ref.watch(addPatientFlowProvider);
    ref.listen(addPatientFlowProvider, (_, next) {
      if (next is AddPatientCreated) widget.onResolved(next.patient.id, _submitted ?? widget.initial);
    });
    final review = state is AddPatientReview ? state : null;
    final busy = state is AddPatientBusy || state is AddPatientCreated;
    final error = switch (state) {
      AddPatientEditing(:final error) => error,
      AddPatientReview(:final error) => error,
      _ => null,
    };
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (error != null) ...[PatientErrorBanner(error: error), const SizedBox(height: 14)],
        // The form stays mounted under the duplicate review, so going back keeps what was typed and touched.
        Offstage(
          offstage: review != null,
          child: TickerMode(
            enabled: review == null,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.stretch,
              children: [
                Text(widget.intro, style: TextStyle(color: AppColors.muted, height: 1.5)),
                const SizedBox(height: 16),
                PatientIdentityForm(
                  initial: widget.initial,
                  uncertain: widget.uncertain,
                  unread: widget.unread,
                  fieldErrors: error == null ? const {} : patientFieldErrors(AppLocalizations.of(context), error),
                  busy: busy,
                  submitLabel: widget.submitLabel,
                  onSubmit: _submit,
                ),
              ],
            ),
          ),
        ),
        if (review != null) DuplicateReview(review: review, busy: busy, onOpen: (id) => widget.onResolved(id, review.values)),
        if (widget.footer != null && review == null) ...[const SizedBox(height: 8), widget.footer!],
      ],
    );
  }
}

class _ConfirmStep extends ConsumerWidget {
  const _ConfirmStep({required this.step});

  final OcrConfirming step;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final flow = ref.read(ocrFlowProvider.notifier);
    final error = step.error;
    if (error == null) {
      return _Centered(
        key: const Key('ocr-confirming'),
        children: [
          const Center(child: CircularProgressIndicator()),
          const SizedBox(height: 16),
          Text(l10n.ocrConfirming, textAlign: TextAlign.center),
        ],
      );
    }
    return _Centered(
      key: const Key('ocr-confirm-failed'),
      children: [
        _Banner(text: '${l10n.ocrConfirmFailed} ${errorMessage(l10n, error)}'),
        const SizedBox(height: 18),
        FilledButton.icon(
          key: const Key('ocr-confirm-retry'),
          onPressed: () => flow.resolved(step.patientId, step.values),
          icon: const Icon(LucideIcons.refreshCw, size: 18),
          label: Text(l10n.ocrRetry),
        ),
        const SizedBox(height: 8),
        TextButton(key: const Key('ocr-confirm-skip'), onPressed: flow.continueWithoutConfirm, child: Text(l10n.ocrConfirmSkip)),
      ],
    );
  }
}

class _Banner extends StatelessWidget {
  const _Banner({super.key, required this.text});

  final String text;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.red50,
      borderRadius: BorderRadius.circular(12),
      border: Border.all(color: AppColors.redLine),
    ),
    child: Row(
      children: [
        Icon(LucideIcons.circleAlert, color: AppColors.red600, size: 20),
        const SizedBox(width: 8),
        Expanded(
          child: Text(text, style: TextStyle(color: AppColors.red600)),
        ),
      ],
    ),
  );
}
