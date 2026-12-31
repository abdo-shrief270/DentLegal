import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/case_models.dart';
import '../case_actions.dart';

/// «بيانات ناقصة»: the draft's «(…)» gaps, the details the template needs and the file did not give.
class GapsCard extends StatelessWidget {
  const GapsCard({super.key, required this.caseId, required this.draft});
  final String caseId;
  final CaseDraft draft;

  @override
  Widget build(BuildContext context) => Container(
    padding: const EdgeInsets.all(12),
    decoration: BoxDecoration(
      color: AppColors.amber50,
      borderRadius: BorderRadius.circular(14),
      border: Border.all(color: AppColors.amberLine),
    ),
    child: Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Icon(LucideIcons.listTodo, color: AppColors.amber600, size: 18),
            const SizedBox(width: 8),
            Expanded(
              child: Text(
                'بيانات ناقصة (${draft.gaps.length})',
                style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.amber600),
              ),
            ),
          ],
        ),
        const SizedBox(height: 4),
        Text(
          draft.canFillGaps
              ? 'المواضع المكتوب فيها «(…)» تحتاج تفاصيل لم ترد في المستندات، مثل رقم السن أو تاريخ زيارة. أكملها قبل الإرسال للمحامي.'
              : 'المواضع المكتوب فيها «(…)» تحتاج تفاصيل لم ترد في المستندات، ويكملها المحامي معك.',
          style: TextStyle(fontSize: 12.5, color: AppColors.amber600),
        ),
        if (draft.canFillGaps) ...[
          const SizedBox(height: 8),
          FilledButton.icon(
            key: const Key('fill-gaps'),
            onPressed: () => showModalBottomSheet<void>(
              context: context,
              isScrollControlled: true,
              showDragHandle: true,
              builder: (_) => GapsSheet(caseId: caseId, gaps: draft.gaps),
            ),
            icon: const Icon(LucideIcons.pencil, size: 18),
            label: const Text('إكمال البيانات'),
          ),
        ],
      ],
    ),
  );
}

class GapsSheet extends ConsumerStatefulWidget {
  const GapsSheet({super.key, required this.caseId, required this.gaps});
  final String caseId;
  final List<DraftGap> gaps;

  @override
  ConsumerState<GapsSheet> createState() => _GapsSheetState();
}

class _GapsSheetState extends ConsumerState<GapsSheet> {
  late final Map<DraftGap, TextEditingController> _fields = {for (final g in widget.gaps) g: TextEditingController()};
  bool _saving = false;

  @override
  void dispose() {
    for (final c in _fields.values) {
      c.dispose();
    }
    super.dispose();
  }

  Future<void> _save() async {
    final values = {
      for (final MapEntry(key: gap, value: c) in _fields.entries)
        if (c.text.trim().isNotEmpty) gap: c.text.trim(),
    };
    if (values.isEmpty) return Navigator.pop(context);
    setState(() => _saving = true);
    try {
      await ref.read(caseActionsProvider.notifier).fillGaps(widget.caseId, values);
      if (mounted) Navigator.pop(context);
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
    child: Column(
      mainAxisSize: MainAxisSize.min,
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Text('إكمال البيانات الناقصة', style: Theme.of(context).textTheme.titleMedium),
        const SizedBox(height: 4),
        Text(
          'اكتب التفصيل المطلوب في كل موضع، دون اسم المريض أو هويته. يمكنك ترك ما لا تعرفه فارغًا.',
          style: TextStyle(fontSize: 12.5, color: AppColors.muted),
        ),
        const SizedBox(height: 8),
        Flexible(
          child: ListView(
            shrinkWrap: true,
            children: [
              for (final (i, gap) in widget.gaps.indexed)
                Padding(
                  padding: const EdgeInsets.only(bottom: 12),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text.rich(
                        TextSpan(
                          style: TextStyle(fontSize: 13, color: AppColors.ink2),
                          children: [
                            TextSpan(text: '${gap.before} '),
                            TextSpan(
                              text: '(…)',
                              style: TextStyle(fontWeight: FontWeight.w700, color: AppColors.amber600),
                            ),
                            TextSpan(text: ' ${gap.after}'),
                          ],
                        ),
                      ),
                      const SizedBox(height: 4),
                      TextField(
                        key: Key('gap-$i'),
                        controller: _fields[gap],
                        maxLength: 300,
                        decoration: const InputDecoration(isDense: true, counterText: '', hintText: 'التفصيل'),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        FilledButton(key: const Key('save-gaps'), onPressed: _saving ? null : _save, child: Text(_saving ? 'جارٍ الحفظ…' : 'حفظ في المسودة')),
      ],
    ),
  );
}
