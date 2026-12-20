import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/dates.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../case_wizard/domain/document_picker.dart';
import '../domain/case_models.dart';
import 'case_labels.dart';
import 'cases_providers.dart';
import 'new_stage_controller.dart';

/// «إضافة مرحلة»: the stage type (only those with an approved template), its date and reference, what is new, and its
/// documents. The documents of the earlier stages are part of the file already.
class NewStagePage extends ConsumerWidget {
  const NewStagePage({super.key, required this.caseId});
  final String caseId;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final provider = newStageControllerProvider(caseId);
    final s = ref.watch(provider);
    final c = ref.read(provider.notifier);
    final available = ref.watch(caseDetailProvider(caseId)).value?.availableStages ?? const {CaseStage.statement};

    Future<void> submit() async {
      try {
        final id = await c.submit();
        if (context.mounted) context.pushReplacement('/cases/$id/processing');
      } on Object catch (e) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }

    void pick(PickSource source) => c.pick(source).catchError((Object e) {
      if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    });

    return Scaffold(
      appBar: AppBar(title: const Text('إضافة مرحلة')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
        children: [
          Text('نوع المرحلة', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 6),
          for (final stage in CaseStage.values)
            Padding(
              padding: const EdgeInsets.only(bottom: 6),
              child: AppCard(
                key: Key('stage-type-${stage.name}'),
                color: s.stage == stage ? AppColors.teal50 : null,
                borderColor: s.stage == stage ? AppColors.teal600 : null,
                onTap: s.stageId != null || !available.contains(stage) ? null : () => c.update((x) => x.copyWith(stage: stage)),
                child: Row(
                  children: [
                    Icon(
                      s.stage == stage ? LucideIcons.circleCheck : LucideIcons.circle,
                      size: 20,
                      color: available.contains(stage) ? AppColors.teal600 : AppColors.faint,
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(
                            stage.label,
                            style: TextStyle(fontWeight: FontWeight.w600, color: available.contains(stage) ? AppColors.ink : AppColors.faint),
                          ),
                          Text(stage.hint, style: TextStyle(fontSize: 12, color: AppColors.muted)),
                        ],
                      ),
                    ),
                    if (!available.contains(stage)) const ToneBadge('بانتظار النموذج', tone: Tone.gray),
                  ],
                ),
              ),
            ),
          const SizedBox(height: 10),
          const Text('تاريخ ورود الطلب', style: TextStyle(fontWeight: FontWeight.w600)),
          const SizedBox(height: 4),
          InkWell(
            borderRadius: BorderRadius.circular(12),
            onTap: s.stageId != null
                ? null
                : () async {
                    final now = DateTime.now();
                    final picked = await showDatePicker(context: context, initialDate: s.receivedOn ?? now, firstDate: DateTime(now.year - 5), lastDate: now);
                    if (picked != null) c.update((x) => x.copyWith(receivedOn: picked));
                  },
            child: InputDecorator(
              decoration: const InputDecoration(suffixIcon: Icon(LucideIcons.calendar, size: 18)),
              child: Text(s.receivedOn == null ? 'اختر التاريخ' : AppDates.gregorian(s.receivedOn!)),
            ),
          ),
          const SizedBox(height: 12),
          TextField(
            key: const Key('stage-reference'),
            enabled: s.stageId == null,
            maxLength: 60,
            onChanged: (v) => c.update((x) => x.copyWith(referenceNo: v)),
            decoration: const InputDecoration(labelText: 'رقم الطلب أو القضية (اختياري)', helperText: 'إن اختلف عن رقم الشكوى الأول.'),
          ),
          const SizedBox(height: 8),
          TextField(
            key: const Key('stage-notes'),
            enabled: s.stageId == null,
            maxLength: 8000,
            minLines: 3,
            maxLines: 8,
            onChanged: (v) => c.update((x) => x.copyWith(notes: v)),
            decoration: const InputDecoration(
              labelText: 'ما الجديد في هذه المرحلة؟',
              hintText: 'مثل: طلب المحقق إفادة ثانية بعد ورود تقرير اللجنة الفنية…',
              helperText: 'دون اسم المريض أو هويته أو رقم جواله.',
            ),
          ),
          const SizedBox(height: 12),
          Text('مستندات المرحلة', style: Theme.of(context).textTheme.titleMedium),
          Text('مستندات المراحل السابقة جزء من ملف القضية ولا داعي لرفعها مرة أخرى.', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
          const SizedBox(height: 8),
          Row(
            children: [
              if (!kIsWeb) ...[
                Expanded(
                  child: OutlinedButton.icon(
                    onPressed: s.picking ? null : () => pick(PickSource.scanner),
                    icon: const Icon(LucideIcons.camera, size: 18),
                    label: const Text('مسح'),
                  ),
                ),
                const SizedBox(width: 8),
              ],
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: s.picking ? null : () => pick(PickSource.pdf),
                  icon: const Icon(LucideIcons.fileText, size: 18),
                  label: const Text('PDF'),
                ),
              ),
              const SizedBox(width: 8),
              Expanded(
                child: OutlinedButton.icon(
                  onPressed: s.picking ? null : () => pick(PickSource.photo),
                  icon: const Icon(LucideIcons.image, size: 18),
                  label: Text(kIsWeb ? 'صورة' : 'المعرض'),
                ),
              ),
            ],
          ),
          if (s.picking) const Padding(padding: EdgeInsets.only(top: 12), child: LinearProgressIndicator()),
          const SizedBox(height: 8),
          for (final d in s.documents)
            ListTile(
              contentPadding: EdgeInsets.zero,
              leading: Icon(
                d.id == s.failedDocumentId ? LucideIcons.fileX : LucideIcons.fileCheck,
                color: d.id == s.failedDocumentId ? AppColors.red600 : AppColors.green600,
              ),
              title: Text(d.name, style: const TextStyle(fontSize: 13.5)),
              subtitle: Text('${d.pages} ص · ${d.sizeLabel}', style: TextStyle(fontSize: 12, color: AppColors.muted)),
              trailing: s.uploaded.contains(d.id)
                  ? const ToneBadge('مرفوع', tone: Tone.green, icon: LucideIcons.lock)
                  : IconButton(tooltip: 'حذف', onPressed: () => c.removeDocument(d.id), icon: const Icon(LucideIcons.x, size: 18)),
            ),
          const SizedBox(height: 12),
          Container(
            padding: const EdgeInsets.all(12),
            decoration: BoxDecoration(color: AppColors.amber50, borderRadius: BorderRadius.circular(12)),
            child: Text(
              'تُحلَّل المرحلة ويُعَدّ ردّها مثل قضية جديدة، وتُحتسب من رصيدك بالقدر نفسه، ثم تُرسل للمحامي للاعتماد.',
              style: TextStyle(fontSize: 12.5, color: AppColors.amber600),
            ),
          ),
        ],
      ),
      bottomNavigationBar: SafeArea(
        child: Padding(
          padding: const EdgeInsets.all(16),
          child: FilledButton.icon(
            key: const Key('submit-stage'),
            onPressed: s.submitting || !s.valid ? null : submit,
            icon: const Icon(LucideIcons.sparkles),
            label: Text(s.submitting ? 'جارٍ الإرسال…' : 'إضافة المرحلة وبدء التحليل'),
          ),
        ),
      ),
    );
  }
}
