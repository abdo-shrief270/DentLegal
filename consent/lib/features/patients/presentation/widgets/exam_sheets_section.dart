import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../../core/l10n/access_errors.dart';
import '../../../../core/theme/consent_theme.dart';
import '../../../../l10n/app_localizations.dart';
import '../../../consents/presentation/widgets/consent_ui.dart';
import '../../domain/patient.dart';
import '../patient_providers.dart';

/// The patient's kept examination sheets (§9.4) as thumbnails, newest first; one opens full screen. The links are
/// signed for five minutes, so an image that no longer loads offers to ask for fresh links.
class ExamSheetsSection extends ConsumerWidget {
  const ExamSheetsSection({super.key, required this.patientId});

  final String patientId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    final value = ref.watch(examSheetsProvider(patientId));
    return switch (value) {
      AsyncValue(value: final sheets?, isLoading: false) when sheets.isEmpty => AppCard(
        key: const Key('patient-sheets-empty'),
        child: Row(
          children: [
            Icon(LucideIcons.fileImage, color: AppColors.faint),
            const SizedBox(width: 10),
            Expanded(
              child: Text(l10n.searchExamSheetsEmpty, style: TextStyle(color: AppColors.muted)),
            ),
          ],
        ),
      ),
      AsyncValue(value: final sheets?, isLoading: false) => SizedBox(
        height: 178,
        child: ListView.separated(
          key: const Key('patient-sheets'),
          scrollDirection: Axis.horizontal,
          itemCount: sheets.length,
          separatorBuilder: (_, _) => const SizedBox(width: 12),
          itemBuilder: (context, i) => _Thumbnail(sheet: sheets[i], patientId: patientId),
        ),
      ),
      AsyncValue(:final error?, isLoading: false) => AppCard(
        key: const Key('patient-sheets-error'),
        child: Row(
          children: [
            Icon(LucideIcons.triangleAlert, color: AppColors.amber600),
            const SizedBox(width: 10),
            Expanded(child: Text(accessErrorMessage(l10n, error) ?? l10n.searchExamSheetsError)),
            TextButton(onPressed: () => ref.invalidate(examSheetsProvider(patientId)), child: Text(l10n.retry)),
          ],
        ),
      ),
      _ => const Padding(
        padding: EdgeInsets.all(20),
        child: Center(child: CircularProgressIndicator()),
      ),
    };
  }
}

class _Thumbnail extends StatelessWidget {
  const _Thumbnail({required this.sheet, required this.patientId});

  final ExamSheet sheet;
  final String patientId;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final date = formatConsentDate(context, sheet.createdAt);
    return Semantics(
      button: true,
      label: l10n.searchExamSheetOpen(date),
      excludeSemantics: true,
      onTap: () => showExamSheet(context, sheet, patientId),
      child: InkWell(
        key: Key('patient-sheet-${sheet.id}'),
        borderRadius: BorderRadius.circular(12),
        onTap: () => showExamSheet(context, sheet, patientId),
        child: SizedBox(
          width: 112,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            children: [
              Expanded(
                child: Container(
                  decoration: BoxDecoration(
                    borderRadius: BorderRadius.circular(12),
                    border: Border.all(color: AppColors.line2),
                  ),
                  clipBehavior: Clip.antiAlias,
                  child: ExamSheetImage(sheet: sheet, thumbnail: true),
                ),
              ),
              const SizedBox(height: 6),
              // One line, scaled down if needed, so every thumbnail keeps the same height.
              FittedBox(
                fit: BoxFit.scaleDown,
                child: Text(l10n.searchExamSheetDate(date), maxLines: 1, style: TextStyle(fontSize: 11.5, color: AppColors.muted)),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// The image of a sheet: the signed link, or in fake mode a drawn synthetic sheet. A link that fails (expired after
/// five minutes, or gone) shows [onFailed]'s message.
class ExamSheetImage extends StatelessWidget {
  const ExamSheetImage({super.key, required this.sheet, this.thumbnail = false, this.onFailed});

  final ExamSheet sheet;
  final bool thumbnail;
  final Widget? onFailed;

  @override
  Widget build(BuildContext context) {
    if (sheet.isFake) return _SampleSheet(seed: sheet.url.hashCode, thumbnail: thumbnail);
    return Image.network(
      sheet.url,
      key: const Key('exam-sheet-image'),
      fit: thumbnail ? BoxFit.cover : BoxFit.contain,
      cacheWidth: thumbnail ? 240 : null,
      loadingBuilder: (context, child, progress) => progress == null ? child : const Center(child: CircularProgressIndicator(strokeWidth: 2)),
      errorBuilder: (context, _, _) => onFailed ?? Center(child: Icon(LucideIcons.imageOff, color: AppColors.faint)),
    );
  }
}

/// The sheet full screen, zoomable. Screenshots are blocked: it shows patient data.
Future<void> showExamSheet(BuildContext context, ExamSheet sheet, String patientId) => showDialog<void>(
  context: context,
  builder: (context) => Dialog.fullscreen(
    key: const Key('exam-sheet-viewer'),
    child: ScreenGuard(
      child: Consumer(
        builder: (context, ref, _) {
          final l10n = AppLocalizations.of(context);
          return Scaffold(
            backgroundColor: AppColors.navy950,
            appBar: AppBar(
              title: Text(l10n.searchExamSheetTitle),
              leading: IconButton(
                tooltip: MaterialLocalizations.of(context).closeButtonTooltip,
                icon: const Icon(LucideIcons.x),
                onPressed: () => Navigator.pop(context),
              ),
            ),
            body: Column(
              children: [
                Expanded(
                  child: InteractiveViewer(
                    maxScale: 5,
                    child: Center(
                      child: Padding(
                        padding: const EdgeInsets.all(12),
                        child: ExamSheetImage(
                          sheet: sheet,
                          onFailed: Column(
                            key: const Key('exam-sheet-expired'),
                            mainAxisSize: MainAxisSize.min,
                            children: [
                              const Icon(LucideIcons.timerOff, color: Colors.white70, size: 36),
                              const SizedBox(height: 10),
                              Text(
                                l10n.searchExamSheetExpired,
                                textAlign: TextAlign.center,
                                style: const TextStyle(color: Colors.white),
                              ),
                              const SizedBox(height: 12),
                              FilledButton(
                                onPressed: () {
                                  ref.invalidate(examSheetsProvider(patientId));
                                  Navigator.pop(context);
                                },
                                style: FilledButton.styleFrom(backgroundColor: BrandColors.primary),
                                child: Text(l10n.searchExamSheetReload),
                              ),
                            ],
                          ),
                        ),
                      ),
                    ),
                  ),
                ),
                SafeArea(
                  top: false,
                  child: Padding(
                    padding: const EdgeInsets.all(12),
                    child: Text(l10n.searchExamSheetDate(formatConsentDate(context, sheet.createdAt)), style: const TextStyle(color: Colors.white70)),
                  ),
                ),
              ],
            ),
          );
        },
      ),
    ),
  ),
);

/// A synthetic examination sheet for fake mode: a header band and ruled lines with blank fields, no data.
class _SampleSheet extends StatelessWidget {
  const _SampleSheet({required this.seed, required this.thumbnail});

  final int seed;
  final bool thumbnail;

  @override
  Widget build(BuildContext context) => AspectRatio(
    aspectRatio: 210 / 297,
    child: CustomPaint(key: const Key('exam-sheet-sample'), painter: _SheetPainter(seed)),
  );
}

class _SheetPainter extends CustomPainter {
  const _SheetPainter(this.seed);

  final int seed;

  @override
  void paint(Canvas canvas, Size size) {
    final w = size.width;
    final h = size.height;
    canvas.drawRect(Offset.zero & size, Paint()..color = const Color(0xFFFBFAF5));
    canvas.drawRect(Rect.fromLTWH(0, 0, w, h * 0.09), Paint()..color = const Color(0xFF2F3596).withValues(alpha: 0.85));
    final line = Paint()
      ..color = const Color(0xFF9AA5AD)
      ..strokeWidth = (w / 220).clamp(0.6, 2.0);
    final ink = Paint()
      ..color = const Color(0xFF1C3D8F)
      ..strokeWidth = (w / 160).clamp(0.8, 2.6)
      ..strokeCap = StrokeCap.round;
    for (var i = 0; i < 9; i++) {
      final y = h * (0.16 + i * 0.075);
      canvas.drawLine(Offset(w * 0.08, y), Offset(w * 0.92, y), line);
      // Handwriting-like strokes on some lines (no readable text).
      if ((seed + i) % 3 != 0) {
        final len = 0.25 + ((seed >> i) & 7) / 20;
        canvas.drawLine(Offset(w * (0.88 - len), y - h * 0.012), Offset(w * 0.86, y - h * 0.016), ink);
      }
    }
    final box = Paint()
      ..style = PaintingStyle.stroke
      ..color = const Color(0xFF9AA5AD)
      ..strokeWidth = line.strokeWidth;
    canvas.drawRect(Rect.fromLTWH(w * 0.08, h * 0.84, w * 0.84, h * 0.1), box);
  }

  @override
  bool shouldRepaint(_SheetPainter old) => old.seed != seed;
}
