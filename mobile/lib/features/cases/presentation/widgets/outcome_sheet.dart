import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:material_ui/material_ui.dart';

import '../../domain/case_models.dart';
import '../../domain/case_stages.dart';
import '../case_actions.dart';
import '../case_labels.dart';
import 'stage_picker.dart';

/// «بماذا انتهت القضية؟»: the outcomes that fit the latest stage first, the others below, and an optional note.
/// Recording one closes the case to new stages; clearing it reopens it.
Future<void> showOutcomeSheet(BuildContext context, DentalCase c) => showModalBottomSheet<void>(
  context: context,
  isScrollControlled: true,
  showDragHandle: true,
  builder: (_) => OutcomeSheet(dentalCase: c),
);

class OutcomeSheet extends ConsumerStatefulWidget {
  const OutcomeSheet({super.key, required this.dentalCase});
  final DentalCase dentalCase;

  @override
  ConsumerState<OutcomeSheet> createState() => _OutcomeSheetState();
}

class _OutcomeSheetState extends ConsumerState<OutcomeSheet> {
  late CaseOutcome? _outcome = widget.dentalCase.outcome?.outcome;
  late final _note = TextEditingController(text: widget.dentalCase.outcome?.note ?? '');
  bool _saving = false;

  @override
  void dispose() {
    _note.dispose();
    super.dispose();
  }

  Future<void> _save(CaseOutcome? outcome) async {
    setState(() => _saving = true);
    try {
      await ref.read(caseActionsProvider.notifier).recordOutcome(widget.dentalCase, outcome, note: _note.text);
      if (mounted) Navigator.pop(context);
    } on Object catch (e) {
      if (mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
    } finally {
      if (mounted) setState(() => _saving = false);
    }
  }

  /// The server's order (fitting outcomes first), or every outcome.
  List<CaseOutcome> get options => widget.dentalCase.outcomeOptions.isEmpty ? CaseOutcome.values : widget.dentalCase.outcomeOptions;

  /// How many of [options] fit the latest stage.
  int get fitting {
    final group = widget.dentalCase.stages.lastOrNull?.stage?.group;
    return group == null ? 0 : options.takeWhile(group.outcomes.contains).length;
  }

  @override
  Widget build(BuildContext context) => Padding(
    padding: EdgeInsets.fromLTRB(16, 0, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
    child: SingleChildScrollView(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text('بماذا انتهت القضية؟', style: Theme.of(context).textTheme.titleMedium),
          const SizedBox(height: 2),
          Text(
            'تظهر النتائج المناسبة للمرحلة الحالية أولًا. بعد تسجيلها لا تُضاف مراحل جديدة، ويمكنك تعديلها أو إلغاؤها.',
            style: TextStyle(fontSize: 12.5, color: AppColors.muted),
          ),
          const SizedBox(height: 10),
          for (final (i, o) in options.indexed) ...[
            if (i == fitting && fitting > 0)
              Padding(
                padding: const EdgeInsets.only(top: 4, bottom: 8),
                child: Text('نتائج أخرى', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
              ),
            ChoiceRow(key: Key('outcome-${o.name}'), title: o.label, hint: o.hint, selected: _outcome == o, onTap: () => setState(() => _outcome = o)),
          ],
          TextField(
            controller: _note,
            maxLength: 1000,
            maxLines: 3,
            minLines: 1,
            decoration: const InputDecoration(labelText: 'ملاحظة (اختياري)', helperText: 'دون اسم المريض أو هويته.'),
          ),
          const SizedBox(height: 8),
          FilledButton(key: const Key('save-outcome'), onPressed: _saving || _outcome == null ? null : () => _save(_outcome), child: const Text('حفظ النتيجة')),
          if (widget.dentalCase.outcome != null)
            TextButton(onPressed: _saving ? null : () => _save(null), child: const Text('إلغاء النتيجة وإعادة فتح القضية')),
        ],
      ),
    ),
  );
}
