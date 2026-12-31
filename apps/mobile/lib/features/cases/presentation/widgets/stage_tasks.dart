import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/dates.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter/foundation.dart' show kIsWeb;
import 'package:flutter/services.dart' show PlatformException;
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../case_wizard/domain/document_picker.dart';
import '../../domain/case_models.dart';
import '../../domain/case_stages.dart';
import '../case_labels.dart';

/// The head of «المتطلبات»: a ring with the tasks done, the stage's group and name.
class RequirementsHeader extends StatelessWidget {
  const RequirementsHeader({super.key, required this.stage, required this.done, required this.total});
  final CaseStage stage;
  final int done;
  final int total;

  @override
  Widget build(BuildContext context) => AppCard(
    child: Row(
      children: [
        SizedBox(
          width: 54,
          height: 54,
          child: Stack(
            alignment: Alignment.center,
            children: [
              SizedBox.expand(
                child: CircularProgressIndicator(
                  value: total == 0 ? 1 : done / total,
                  strokeWidth: 5,
                  color: AppColors.teal600,
                  backgroundColor: AppColors.line,
                ),
              ),
              Directionality(
                textDirection: TextDirection.ltr,
                child: Text('$done/$total', style: const TextStyle(fontWeight: FontWeight.w700)),
              ),
            ],
          ),
        ),
        const SizedBox(width: 12),
        Expanded(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              ToneBadge(stage.group.label, tone: stage.group.tone, icon: stage.group.icon),
              const SizedBox(height: 2),
              Text(stage.label, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 16)),
              Text(done >= total ? 'اكتملت المتطلبات' : 'أكمل ${total - done} من المهام للمتابعة', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
            ],
          ),
        ),
      ],
    ),
  );
}

/// One task of «المتطلبات»: done or not, opened to fill it in.
class TaskCard extends StatelessWidget {
  const TaskCard({super.key, required this.done, required this.title, required this.subtitle, required this.open, required this.onToggle, this.child});
  final bool done;
  final String title;
  final String subtitle;
  final bool open;
  final VoidCallback onToggle;
  final Widget? child;

  @override
  Widget build(BuildContext context) => Padding(
    padding: const EdgeInsets.only(bottom: 8),
    child: AppCard(
      borderColor: open ? AppColors.teal500 : null,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          InkWell(
            onTap: child == null ? null : onToggle,
            child: Row(
              children: [
                Icon(done ? LucideIcons.circleCheck : LucideIcons.circle, color: done ? AppColors.green600 : AppColors.amber600),
                const SizedBox(width: 10),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(title, style: const TextStyle(fontWeight: FontWeight.w700, fontSize: 14)),
                      Text(
                        subtitle,
                        maxLines: 2,
                        overflow: TextOverflow.ellipsis,
                        style: TextStyle(fontSize: 12, color: AppColors.muted),
                      ),
                    ],
                  ),
                ),
                if (child != null) Icon(open ? LucideIcons.chevronUp : LucideIcons.chevronDown, color: AppColors.faint, size: 18),
              ],
            ),
          ),
          if (open && child != null) ...[const SizedBox(height: 4), child!],
        ],
      ),
    ),
  );
}

Widget fieldLabel(String text) => Padding(
  padding: const EdgeInsets.only(top: 12, bottom: 6),
  child: Text(text, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
);

String isoDay(DateTime d) => '${d.year.toString().padLeft(4, '0')}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

/// A date field: past dates only, unless [future] (a hearing, a session, a policy's end).
class StageDateField extends StatelessWidget {
  const StageDateField({super.key, required this.value, required this.onPick, this.future = false, this.enabled = true});
  final DateTime? value;
  final ValueChanged<DateTime> onPick;
  final bool future;
  final bool enabled;

  @override
  Widget build(BuildContext context) => InkWell(
    borderRadius: BorderRadius.circular(12),
    onTap: !enabled
        ? null
        : () async {
            final now = DateTime.now();
            final last = future ? DateTime(now.year + 3) : now;
            final initial = value == null || value!.isAfter(last) ? (future ? now : now) : value!;
            final picked = await showDatePicker(context: context, initialDate: initial, firstDate: DateTime(now.year - 5), lastDate: last);
            if (picked != null) onPick(picked);
          },
    child: InputDecorator(
      decoration: const InputDecoration(suffixIcon: Icon(LucideIcons.calendar, size: 18)),
      child: Text(value == null ? 'اختر التاريخ' : AppDates.gregorian(value!), style: TextStyle(color: value == null ? AppColors.faint : AppColors.ink)),
    ),
  );
}

/// The stage's data form: the body it answers, its reference and date (named per group), then the details only this
/// stage asks for. Controlled: every change goes through the callbacks.
class StageDataForm extends StatelessWidget {
  const StageDataForm({
    super.key,
    required this.stage,
    required this.authority,
    required this.referenceNo,
    required this.receivedOn,
    required this.data,
    required this.onAuthority,
    required this.onReference,
    required this.onReceivedOn,
    required this.onField,
  });
  final CaseStage stage;
  final String authority;
  final String referenceNo;
  final DateTime? receivedOn;
  final Map<String, String> data;
  final ValueChanged<String> onAuthority;
  final ValueChanged<String> onReference;
  final ValueChanged<DateTime> onReceivedOn;
  final void Function(String key, String value) onField;

  @override
  Widget build(BuildContext context) {
    final (authorityLabel, referenceLabel, dateLabel) = stage.commonLabels;
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        if (!stage.guidanceOnly) ...[
          fieldLabel(authorityLabel),
          TextFormField(
            key: const Key('stage-authority'),
            initialValue: authority,
            maxLength: 200,
            onChanged: onAuthority,
            decoration: const InputDecoration(counterText: ''),
          ),
          Row(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    fieldLabel(referenceLabel),
                    TextFormField(key: const Key('stage-reference'), initialValue: referenceNo, onChanged: onReference),
                  ],
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    fieldLabel(dateLabel),
                    StageDateField(value: receivedOn, onPick: onReceivedOn),
                  ],
                ),
              ),
            ],
          ),
        ],
        for (final f in stage.fields) ...[
          fieldLabel(f.required ? f.label : '${f.label} (اختياري)'),
          if (f.kind == StageFieldKind.date)
            StageDateField(value: DateTime.tryParse(data[f.key] ?? ''), future: f.future, onPick: (d) => onField(f.key, isoDay(d)))
          else
            TextFormField(
              key: Key('stage-${f.key}'),
              initialValue: data[f.key] ?? '',
              maxLength: f.maxLength,
              minLines: f.kind == StageFieldKind.paragraph ? 3 : 1,
              maxLines: f.kind == StageFieldKind.paragraph ? 8 : 1,
              onChanged: (v) => onField(f.key, v),
              decoration: InputDecoration(hintText: f.hint, helperText: f.kind == StageFieldKind.paragraph ? 'دون اسم المريض أو هويته.' : null),
            ),
        ],
      ],
    );
  }
}

/// The photo-library source, as the dentist sees it in every place a document is attached.
const importFromLibraryLabel = 'استيراد من الاستوديو';

/// Asks where a file comes from: the camera, the photo library (several photos at once) or a PDF. No camera in a
/// browser, where the library is the images file chooser.
Future<PickSource?> showPickSourceSheet(BuildContext context) => showModalBottomSheet<PickSource>(
  context: context,
  showDragHandle: true,
  builder: (context) => SafeArea(
    child: Column(
      mainAxisSize: MainAxisSize.min,
      children: [
        if (!kIsWeb)
          ListTile(
            key: const Key('source-scanner'),
            leading: const Icon(LucideIcons.camera),
            title: const Text('تصوير بالكاميرا'),
            onTap: () => Navigator.pop(context, PickSource.scanner),
          ),
        ListTile(
          key: const Key('source-photo'),
          leading: const Icon(LucideIcons.images),
          title: const Text(importFromLibraryLabel),
          subtitle: Text(kIsWeb ? 'صور JPG أو PNG من جهازك، حتى $maxPhotosPerPick في كل مرة' : 'اختر حتى $maxPhotosPerPick صور، كل صورة مستند'),
          onTap: () => Navigator.pop(context, PickSource.photo),
        ),
        ListTile(
          key: const Key('source-pdf'),
          leading: const Icon(LucideIcons.fileText),
          title: const Text('ملف PDF'),
          onTap: () => Navigator.pop(context, PickSource.pdf),
        ),
      ],
    ),
  ),
);

/// Shows how a pick went: the controller's summary (several attached, some refused) or its error.
void showPickOutcome(BuildContext context, Future<String?> pick) {
  void show(String text) {
    if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(text)));
  }

  pick.then(
    (summary) {
      if (summary != null) show(summary);
    },
    onError: (Object e) => show(
      e is PlatformException && e.code.contains('access_denied')
          ? 'لا يملك التطبيق إذنًا بالوصول إلى الصور: اسمح به من إعدادات الجهاز.'
          : e is PlatformException
          ? 'تعذّر فتح الملفات، حاول مرة أخرى.'
          : e.toString(),
    ),
  );
}

/// A checklist document: attach it, see it attached, or remove it before it is uploaded.
class RequirementTile extends StatelessWidget {
  const RequirementTile({
    super.key,
    required this.requirement,
    required this.files,
    required this.onAttach,
    required this.onRemove,
    this.uploaded = const {},
    this.failedId,
    this.picking = false,
    this.optionalNote,
  });
  final StageRequirement requirement;
  final List<CaseDocument> files;
  final ValueChanged<PickSource> onAttach;
  final ValueChanged<String> onRemove;
  final Set<String> uploaded;
  final String? failedId;
  final bool picking;

  /// Shown instead of «اختياري», e.g. when an earlier stage's file may already hold it.
  final String? optionalNote;

  @override
  Widget build(BuildContext context) {
    final done = files.isNotEmpty;
    return Padding(
      padding: const EdgeInsets.only(bottom: 8),
      child: AppCard(
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 10),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          children: [
            Row(
              children: [
                Container(
                  width: 40,
                  height: 40,
                  decoration: BoxDecoration(color: done ? AppColors.green50 : AppColors.bg2, borderRadius: BorderRadius.circular(11)),
                  child: Icon(done ? LucideIcons.check : LucideIcons.fileText, color: done ? AppColors.green600 : AppColors.muted, size: 20),
                ),
                const SizedBox(width: 12),
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(requirement.label, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                      Text(
                        done ? '${files.length} ${files.length == 1 ? 'ملف' : 'ملفات'}' : (requirement.required ? 'مطلوب' : (optionalNote ?? 'اختياري')),
                        style: TextStyle(fontSize: 12, color: requirement.required && !done ? AppColors.amber600 : AppColors.muted),
                      ),
                    ],
                  ),
                ),
                OutlinedButton.icon(
                  key: Key('attach-${requirement.key}'),
                  style: OutlinedButton.styleFrom(minimumSize: const Size(0, 36), padding: const EdgeInsets.symmetric(horizontal: 12)),
                  onPressed: picking
                      ? null
                      : () async {
                          final source = await showPickSourceSheet(context);
                          if (source != null) onAttach(source);
                        },
                  icon: Icon(done ? LucideIcons.plus : LucideIcons.paperclip, size: 16),
                  label: Text(done ? 'إضافة' : 'إرفاق', style: const TextStyle(fontSize: 13)),
                ),
              ],
            ),
            for (final d in files)
              Padding(
                padding: const EdgeInsets.only(top: 6),
                child: Row(
                  children: [
                    Icon(
                      d.id == failedId ? LucideIcons.fileX : (d.isImage ? LucideIcons.image : LucideIcons.fileCheck),
                      size: 16,
                      color: d.id == failedId ? AppColors.red600 : AppColors.green600,
                    ),
                    const SizedBox(width: 6),
                    Expanded(
                      child: Text('${d.name} · ${d.sizeLabel}', maxLines: 1, overflow: TextOverflow.ellipsis, style: const TextStyle(fontSize: 12.5)),
                    ),
                    if (uploaded.contains(d.id))
                      const ToneBadge('مرفوع ومشفّر', tone: Tone.green, icon: LucideIcons.lock)
                    else if (d.id == failedId)
                      const ToneBadge('لم يكتمل الرفع', tone: Tone.red, icon: LucideIcons.wifiOff)
                    else
                      InkWell(
                        onTap: () => onRemove(d.id),
                        child: Padding(
                          padding: const EdgeInsets.all(4),
                          child: Icon(LucideIcons.x, size: 16, color: AppColors.muted),
                        ),
                      ),
                  ],
                ),
              ),
          ],
        ),
      ),
    );
  }
}
