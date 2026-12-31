import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/dates.dart';
import 'package:dl_core/widgets/async_view.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';
import 'package:printing/printing.dart';

import '../data/approved_pdf.dart';
import '../domain/case_models.dart';
import 'cases_providers.dart';
import 'widgets/draft_paper.dart';

/// «الرد المعتمد» (m13/m14): lawyer name + approval date in both calendars. No verification code (Project 2).
class ApprovedPage extends ConsumerWidget {
  const ApprovedPage({super.key, required this.caseId});
  final String caseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) => Scaffold(
    appBar: AppBar(title: const Text('الرد المعتمد')),
    body: AsyncView<CaseDraft>(
      value: ref.watch(caseDraftProvider(caseId)),
      onRetry: () => ref.invalidate(caseDraftProvider(caseId)),
      builder: (draft) => ListView(
        padding: const EdgeInsets.fromLTRB(16, 4, 16, 24),
        children: [
          Container(
            padding: const EdgeInsets.all(14),
            decoration: BoxDecoration(
              color: AppColors.gold100,
              borderRadius: BorderRadius.circular(14),
              border: Border.all(color: AppColors.gold500, width: 1.5),
            ),
            child: Row(
              children: [
                Container(
                  width: 48,
                  height: 48,
                  decoration: BoxDecoration(
                    shape: BoxShape.circle,
                    border: Border.all(color: AppColors.gold500, width: 2),
                  ),
                  child: Icon(LucideIcons.stamp, color: AppColors.gold600),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(
                        'معتمد قانونيًا',
                        style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.goldInk),
                      ),
                      Text(draft.approvedBy ?? '', style: TextStyle(fontSize: 12.5, color: AppColors.goldInk)),
                      if (draft.approvedAt != null)
                        Text(
                          '${AppDates.both(draft.approvedAt!)} · ${AppDates.time(draft.approvedAt!)}',
                          style: TextStyle(fontSize: 12, color: AppColors.goldInk2),
                        ),
                    ],
                  ),
                ),
              ],
            ),
          ),
          const SizedBox(height: 12),
          DraftPaper(draft: draft),
        ],
      ),
    ),
    bottomNavigationBar: SafeArea(
      child: Padding(
        padding: const EdgeInsets.all(16),
        child: _ExportButton(caseId: caseId),
      ),
    ),
  );
}

/// «تصدير PDF»: the approved response with the lawyer's stamp, shared through the phone's share sheet (downloaded in a
/// browser).
class _ExportButton extends ConsumerStatefulWidget {
  const _ExportButton({required this.caseId});
  final String caseId;

  @override
  ConsumerState<_ExportButton> createState() => _ExportButtonState();
}

class _ExportButtonState extends ConsumerState<_ExportButton> {
  bool _busy = false;

  Future<void> _export() async {
    setState(() => _busy = true);
    try {
      final c = await ref.read(caseDetailProvider(widget.caseId).future);
      final draft = await ref.read(caseDraftProvider(widget.caseId).future);
      final bytes = await ApprovedPdf.build(c, draft);
      await Printing.sharePdf(bytes: bytes, filename: ApprovedPdf.fileName(c));
    } on Object {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(const SnackBar(content: Text('تعذّر إنشاء ملف PDF. حاول مرة أخرى.')));
    } finally {
      if (mounted) setState(() => _busy = false);
    }
  }

  @override
  Widget build(BuildContext context) {
    final ready = ref.watch(caseDraftProvider(widget.caseId)).hasValue;
    return FilledButton.icon(
      onPressed: ready && !_busy ? _export : null,
      icon: _busy
          ? const SizedBox.square(dimension: 18, child: CircularProgressIndicator(strokeWidth: 2, color: Colors.white))
          : const Icon(LucideIcons.fileDown),
      label: const Text(kIsWeb ? 'تنزيل PDF بختم الاعتماد' : 'تصدير PDF بختم الاعتماد'),
    );
  }
}
