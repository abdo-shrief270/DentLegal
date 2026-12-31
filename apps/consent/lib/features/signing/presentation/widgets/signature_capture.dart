import 'dart:typed_data';

import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../l10n/app_localizations.dart';
import '../../domain/ink.dart';
import 'signature_pad.dart';

/// The signature pad with its controls: clear, preview and confirm while drawing; redraw once the signature is
/// accepted. Confirm runs the minimum-content check on the device, then hands the PNG to [onConfirm] (the upload).
/// The image is not kept here after that.
class SignatureCapture extends StatefulWidget {
  const SignatureCapture({
    super.key,
    required this.accepted,
    required this.busy,
    required this.onConfirm,
    required this.onRedraw,
    this.padHeight = 220,
    this.title,
  });

  /// The server accepted the uploaded signature: the pad is locked until «إعادة الرسم».
  final bool accepted;
  final bool busy;
  final Future<bool> Function(Uint8List png) onConfirm;
  final VoidCallback onRedraw;
  final double padHeight;

  /// The heading above the pad; «التوقيع بخط اليد» by default (a witness's pad says whose it is).
  final String? title;

  @override
  State<SignatureCapture> createState() => _SignatureCaptureState();
}

class _SignatureCaptureState extends State<SignatureCapture> {
  final _controller = SignatureController();
  SignatureCheck? _problem;
  bool _exporting = false;

  @override
  void initState() {
    super.initState();
    _controller.addListener(_changed);
  }

  void _changed() {
    if (_problem != null) setState(() => _problem = null);
  }

  @override
  void dispose() {
    _controller
      ..removeListener(_changed)
      ..dispose();
    super.dispose();
  }

  bool get _busy => widget.busy || _exporting;

  Future<void> _confirm() async {
    final check = _controller.check();
    if (check != SignatureCheck.ok) {
      setState(() => _problem = check);
      return;
    }
    setState(() => _exporting = true);
    try {
      final png = await _controller.toPng();
      if (!mounted) return;
      setState(() => _exporting = false);
      await widget.onConfirm(png);
    } finally {
      if (mounted && _exporting) setState(() => _exporting = false);
    }
  }

  Future<void> _preview() async {
    final l10n = AppLocalizations.of(context);
    setState(() => _exporting = true);
    final Uint8List png;
    try {
      png = await _controller.toPng();
    } finally {
      if (mounted) setState(() => _exporting = false);
    }
    if (!mounted) return;
    // In the caller's language and direction (patient mode overrides the app's).
    final locale = Localizations.localeOf(context);
    await showDialog<void>(
      context: context,
      builder: (dialogContext) => Localizations.override(
        context: dialogContext,
        locale: locale,
        child: AlertDialog(
          key: const Key('signature-preview-dialog'),
          title: Text(l10n.signPadPreviewTitle),
          content: DecoratedBox(
            decoration: BoxDecoration(
              color: Colors.white,
              border: Border.all(color: AppColors.line),
              borderRadius: BorderRadius.circular(8),
            ),
            child: Image.memory(png, key: const Key('signature-preview-image'), width: 420, fit: BoxFit.contain),
          ),
          actions: [TextButton(onPressed: () => Navigator.of(dialogContext).pop(), child: Text(l10n.signClose))],
        ),
      ),
    );
  }

  void _redraw() {
    _controller.clear();
    widget.onRedraw();
  }

  String? _problemText(AppLocalizations l10n) => switch (_problem) {
    SignatureCheck.blank => l10n.signPadBlank,
    SignatureCheck.tooShort => l10n.signPadTooShort,
    SignatureCheck.tooSmall => l10n.signPadTooSmall,
    _ => null,
  };

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final problem = _problemText(l10n);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(LucideIcons.signature, size: 18, color: AppColors.ink2),
            const SizedBox(width: 6),
            Expanded(
              child: Text(widget.title ?? l10n.signPadTitle, style: const TextStyle(fontWeight: FontWeight.w800, fontSize: 15)),
            ),
            if (widget.accepted) ToneBadge(l10n.signPadAccepted, key: const Key('signature-accepted'), tone: Tone.green, icon: LucideIcons.check),
          ],
        ),
        const SizedBox(height: 8),
        SignaturePad(controller: _controller, enabled: !widget.accepted && !_busy, hint: l10n.signPadHint, height: widget.padHeight),
        if (problem != null) ...[
          const SizedBox(height: 6),
          Text(
            problem,
            key: const Key('signature-problem'),
            style: TextStyle(color: AppColors.red600, fontSize: 13, fontWeight: FontWeight.w600),
          ),
        ],
        const SizedBox(height: 8),
        ListenableBuilder(
          listenable: _controller,
          builder: (context, _) {
            final empty = _controller.isEmpty;
            if (widget.accepted) {
              return Align(
                alignment: AlignmentDirectional.centerStart,
                child: OutlinedButton.icon(
                  key: const Key('signature-redraw'),
                  onPressed: _busy ? null : _redraw,
                  icon: const Icon(LucideIcons.rotateCcw, size: 18),
                  label: Text(l10n.signPadRedraw),
                ),
              );
            }
            return Wrap(
              spacing: 8,
              runSpacing: 8,
              alignment: WrapAlignment.spaceBetween,
              children: [
                TextButton.icon(
                  key: const Key('signature-clear'),
                  onPressed: empty || _busy ? null : _controller.clear,
                  icon: const Icon(LucideIcons.eraser, size: 18),
                  label: Text(l10n.signPadClear),
                ),
                OutlinedButton.icon(
                  key: const Key('signature-preview'),
                  onPressed: empty || _busy ? null : _preview,
                  icon: const Icon(LucideIcons.eye, size: 18),
                  label: Text(l10n.signPadPreview),
                ),
                FilledButton.icon(
                  key: const Key('signature-confirm'),
                  onPressed: _busy ? null : _confirm,
                  icon: _busy
                      ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
                      : const Icon(LucideIcons.check, size: 18),
                  label: Text(l10n.signPadConfirm),
                ),
              ],
            );
          },
        ),
      ],
    );
  }
}
