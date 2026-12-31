import 'dart:typed_data';

import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/bidi.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/async_view.dart';
import 'package:dl_core/widgets/section_title.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:file_picker/file_picker.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../domain/clinic_models.dart';
import 'clinic_data_providers.dart';
import 'clinic_details_page.dart' show ReadOnlyNotice;
import 'clinic_providers.dart';
import 'clinic_ui.dart';
import 'consent_page_preview.dart';

/// A picked logo file: its name and bytes (read into memory: a browser gives no path).
typedef PickedLogo = ({String name, Uint8List bytes});

/// Opens the file chooser for a logo (PNG, JPEG, WebP, SVG). Overridden in tests.
final logoPickerProvider = Provider<Future<PickedLogo?> Function()>((ref) => _pickLogo);

Future<PickedLogo?> _pickLogo() async {
  final file = await FilePicker.pickFile(type: FileType.custom, allowedExtensions: const ['png', 'jpg', 'jpeg', 'webp', 'svg']);
  if (file == null) return null;
  return (name: file.name, bytes: await file.readAsBytes());
}

/// The clinic's logos and how the active one sits on a consent's first page: upload, activate, and the display
/// height (12–30 mm) with a live preview. Members who don't manage the clinic see it read-only.
class BrandingPage extends ConsumerStatefulWidget {
  const BrandingPage({super.key, required this.clinicId});

  final String clinicId;

  @override
  ConsumerState<BrandingPage> createState() => _BrandingPageState();
}

class _BrandingPageState extends ConsumerState<BrandingPage> {
  /// The slider's value while it moves, before it is saved.
  double? _heightMm;
  bool _uploading = false;
  String? _activating;

  void _refresh() => refreshClinic(ref, widget.clinicId);

  Future<void> _saveHeight(double mm) async {
    try {
      await ref.read(clinicRepositoryProvider).updateBranding(widget.clinicId, logoMaxHeightMm: LogoHeight.clamp(mm));
      _refresh();
    } on Object catch (e) {
      if (!mounted) return;
      setState(() => _heightMm = null);
      showClinicError(context, e);
    }
  }

  Future<void> _activate(ClinicLogo logo) async {
    setState(() => _activating = logo.id);
    try {
      await ref.read(clinicRepositoryProvider).updateBranding(widget.clinicId, activeLogoId: logo.id);
      _refresh();
    } on Object catch (e) {
      if (mounted) showClinicError(context, e);
    } finally {
      if (mounted) setState(() => _activating = null);
    }
  }

  Future<void> _upload(ClinicBranding branding) async {
    final picked = await ref.read(logoPickerProvider)();
    if (picked == null || !mounted) return;
    setState(() => _uploading = true);
    try {
      await ref
          .read(clinicRepositoryProvider)
          .uploadLogo(widget.clinicId, bytes: picked.bytes, filename: picked.name, activate: branding.activeLogoId == null || branding.logos.isEmpty);
      _refresh();
      if (mounted) showClinicMessage(context, AppLocalizations.of(context).brandingUploaded);
    } on Object catch (e) {
      if (mounted) showClinicError(context, e);
    } finally {
      if (mounted) setState(() => _uploading = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final branding = ref.watch(clinicBrandingProvider(widget.clinicId));
    final clinic = ref.watch(clinicDetailsProvider(widget.clinicId));
    // Kept on screen while a change reloads them (no spinner flash).
    final (b, c) = (branding.value, clinic.value);
    final AsyncValue<(ClinicBranding, Clinic)> both = b != null && c != null
        ? AsyncData((b, c))
        : (branding.hasError || clinic.hasError)
        ? AsyncError(branding.error ?? clinic.error!, StackTrace.empty)
        : const AsyncLoading();
    return Scaffold(
      appBar: AppBar(title: Text(l10n.brandingTitle)),
      body: SafeArea(
        child: AsyncView(
          value: both,
          errorText: both.hasError ? clinicErrorText(l10n, both.error!) : '',
          retryText: l10n.retry,
          onRetry: _refresh,
          builder: (data) => _body(context, data.$1, data.$2),
        ),
      ),
    );
  }

  Widget _body(BuildContext context, ClinicBranding branding, Clinic clinic) {
    final l10n = AppLocalizations.of(context);
    final canManage = clinic.myRole.canManage;
    final height = _heightMm ?? branding.logoMaxHeightMm.toDouble();
    return ListView(
      padding: const EdgeInsets.fromLTRB(18, 8, 18, 28),
      children: [
        if (!canManage) ...[ReadOnlyNotice(text: l10n.brandingReadOnly), const SizedBox(height: 12)],
        SectionTitle(l10n.brandingPreviewTitle, icon: LucideIcons.fileText),
        Center(
          child: ConstrainedBox(
            constraints: const BoxConstraints(maxWidth: 360),
            child: ConsentFirstPagePreview(nameAr: clinic.nameAr, nameEn: clinic.nameEn, logo: branding.activeLogo, logoHeightMm: height),
          ),
        ),
        const SizedBox(height: 6),
        Text(
          l10n.brandingPreviewHint,
          textAlign: TextAlign.center,
          style: TextStyle(color: AppColors.faint, fontSize: 12),
        ),
        SectionTitle(
          l10n.brandingHeightTitle,
          icon: LucideIcons.ruler,
          trailing: Text(
            l10n.brandingHeightValue(height.round()),
            key: const Key('branding-height-value'),
            style: const TextStyle(fontWeight: FontWeight.w700),
          ),
        ),
        Slider(
          key: const Key('branding-height-slider'),
          min: LogoHeight.min.toDouble(),
          max: LogoHeight.max.toDouble(),
          divisions: LogoHeight.max - LogoHeight.min,
          value: height.clamp(LogoHeight.min.toDouble(), LogoHeight.max.toDouble()),
          label: l10n.brandingHeightValue(height.round()),
          onChanged: canManage ? (v) => setState(() => _heightMm = v) : null,
          onChangeEnd: canManage ? _saveHeight : null,
        ),
        Text(l10n.brandingHeightHint, style: TextStyle(color: AppColors.muted, fontSize: 12.5)),
        SectionTitle(
          l10n.brandingLogosTitle,
          icon: LucideIcons.images,
          trailing: canManage
              ? FilledButton.tonalIcon(
                  key: const Key('branding-upload'),
                  onPressed: _uploading ? null : () => _upload(branding),
                  icon: _uploading
                      ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2))
                      : const Icon(LucideIcons.upload, size: 18),
                  label: Text(l10n.brandingUpload),
                  // The theme's full-width minimum can't apply inside the title row.
                  style: FilledButton.styleFrom(minimumSize: const Size(0, 40)),
                )
              : null,
        ),
        if (canManage) ...[Text(l10n.brandingUploadRules, style: TextStyle(color: AppColors.muted, fontSize: 12.5)), const SizedBox(height: 10)],
        if (branding.logos.isEmpty)
          AppCard(
            child: Row(
              children: [
                Icon(LucideIcons.imageOff, color: AppColors.faint),
                const SizedBox(width: 10),
                Expanded(
                  child: Text(l10n.brandingNoLogos, style: TextStyle(color: AppColors.muted)),
                ),
              ],
            ),
          ),
        for (final logo in branding.logos) ...[
          _LogoTile(
            logo: logo,
            active: logo.id == branding.activeLogoId,
            busy: _activating == logo.id,
            onActivate: canManage && logo.id != branding.activeLogoId ? () => _activate(logo) : null,
          ),
          const SizedBox(height: 10),
        ],
      ],
    );
  }
}

class _LogoTile extends StatelessWidget {
  const _LogoTile({required this.logo, required this.active, required this.busy, this.onActivate});

  final ClinicLogo logo;
  final bool active;
  final bool busy;
  final VoidCallback? onActivate;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    return AppCard(
      key: Key('branding-logo-${logo.id}'),
      borderColor: active ? BrandColors.primary : null,
      child: Row(
        children: [
          Container(
            width: 92,
            height: 56,
            padding: const EdgeInsets.all(6),
            decoration: BoxDecoration(
              color: Colors.white,
              borderRadius: BorderRadius.circular(10),
              border: Border.all(color: AppColors.line),
            ),
            child: ClinicLogoImage(logo: logo),
          ),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(ltr('${logo.widthPx} × ${logo.heightPx} px'), style: const TextStyle(fontWeight: FontWeight.w600)),
                const SizedBox(height: 4),
                if (active) ToneBadge(l10n.brandingActive, tone: Tone.green, icon: LucideIcons.check),
              ],
            ),
          ),
          if (onActivate != null)
            TextButton(
              key: Key('branding-activate-${logo.id}'),
              onPressed: busy ? null : onActivate,
              child: busy ? const SizedBox.square(dimension: 16, child: CircularProgressIndicator(strokeWidth: 2)) : Text(l10n.brandingActivate),
            ),
        ],
      ),
    );
  }
}
