import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/dictation_button.dart';
import '../../case_wizard/domain/document_picker.dart';
import '../domain/case_models.dart';
import '../domain/case_stages.dart';
import 'case_labels.dart';
import 'cases_providers.dart';
import 'new_stage_controller.dart';
import 'widgets/journey_stepper.dart';
import 'widgets/stage_picker.dart';
import 'widgets/stage_tasks.dart';

/// «إضافة مرحلة»: the stage (group cards and sheet, the usual next stages first), then its requirements as a task
/// list. The documents of the earlier stages are part of the file already. [initialStage] preselects one (e.g. the
/// court after a settlement that didn't happen).
class NewStagePage extends ConsumerStatefulWidget {
  const NewStagePage({super.key, required this.caseId, this.initialStage});
  final String caseId;
  final CaseStage? initialStage;

  @override
  ConsumerState<NewStagePage> createState() => _NewStagePageState();
}

class _NewStagePageState extends ConsumerState<NewStagePage> {
  @override
  void initState() {
    super.initState();
    Future.microtask(() async {
      final c = ref.read(newStageControllerProvider(widget.caseId).notifier);
      try {
        c.prefill(await ref.read(caseDetailProvider(widget.caseId).future));
      } on Object {
        // The form still works empty: the server falls back to the first stage's body and reference.
      }
      final initial = widget.initialStage;
      if (initial != null && mounted) {
        c
          ..pickStage(initial)
          ..next();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final provider = newStageControllerProvider(widget.caseId);
    final s = ref.watch(provider);
    final c = ref.read(provider.notifier);
    final suggested = ref.watch(caseDetailProvider(widget.caseId)).value?.nextStages ?? const [];

    Future<void> submit() async {
      try {
        final id = await c.submit();
        if (context.mounted) context.pushReplacement(s.guidanceOnly ? '/cases/$id' : '/cases/$id/processing');
      } on Object catch (e) {
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }

    return PopScope(
      canPop: s.step == 1 || s.stageId != null,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) c.back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            children: [
              const Text('إضافة مرحلة'),
              Text(
                'الخطوة ${s.step} من 2 · ${s.step == 1 ? 'المرحلة' : 'المتطلبات'}',
                style: TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w500),
              ),
            ],
          ),
        ),
        body: s.step == 1 ? _pick(context, s, c, suggested) : _requirements(context, s, c),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: s.step == 1
                ? FilledButton(key: const Key('stage-next'), onPressed: s.stage == null ? null : c.next, child: const Text('التالي'))
                : FilledButton.icon(
                    key: const Key('submit-stage'),
                    onPressed: s.submitting || !s.valid ? null : submit,
                    icon: Icon(s.guidanceOnly ? LucideIcons.check : LucideIcons.sparkles),
                    label: Text(switch ((s.submitting, s.valid)) {
                      (true, _) => 'جارٍ الإرسال…',
                      (false, false) => 'أكمل المهام المتبقية (${s.tasksLeft})',
                      _ => s.guidanceOnly ? 'إضافة المرحلة' : (s.stageId != null ? 'إعادة المحاولة' : 'إضافة المرحلة وبدء التحليل'),
                    }),
                  ),
          ),
        ),
      ),
    );
  }

  Widget _pick(BuildContext context, NewStageState s, NewStageController c, List<CaseStage> suggested) => ListView(
    padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
    children: [
      Text('إلى أين انتقلت القضية؟', style: Theme.of(context).textTheme.titleMedium),
      Text('اختر نوع المرحلة ثم الخطوة بالتحديد. نعرض المعتاد بعد مرحلتك أولًا.', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
      const SizedBox(height: 10),
      StageGroupCards(selected: s.stage, onPick: c.pickStage, suggested: suggested),
      if (s.stage case final stage?)
        ChoiceRow(
          title: stage.label,
          hint: stage.group.ends,
          selected: true,
          leading: StageDot(icon: stage.group.icon, color: stage.group.tone.colors.$2, filled: true, size: 32),
        ),
    ],
  );

  Widget _requirements(BuildContext context, NewStageState s, NewStageController c) {
    final stage = s.stage!;
    final locked = s.stageId != null;
    void attach(PickSource source, String key) => showPickOutcome(context, c.pick(source, requirementKey: key));
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        RequirementsHeader(stage: stage, done: s.tasksDone, total: s.tasksTotal),
        const SizedBox(height: 10),
        TaskCard(
          key: const Key('task-stage'),
          done: s.stageDataDone,
          title: stage.guidanceOnly ? 'موعد جلسة الصلح' : 'بيانات ${stage.label}',
          subtitle: stage.guidanceOnly ? 'اختياري' : [s.authority.trim(), s.referenceNo.trim()].where((x) => x.isNotEmpty).join(' · '),
          open: s.openTask == 'stage' && !locked,
          onToggle: () => c.toggleTask('stage'),
          child: locked
              ? null
              : Column(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    StageDataForm(
                      stage: stage,
                      authority: s.authority,
                      referenceNo: s.referenceNo,
                      receivedOn: s.receivedOn,
                      data: s.stageData,
                      onAuthority: (v) => c.update((x) => x.copyWith(authority: v)),
                      onReference: (v) => c.update((x) => x.copyWith(referenceNo: v)),
                      onReceivedOn: (d) => c.update((x) => x.copyWith(receivedOn: d)),
                      onField: c.setStageField,
                    ),
                    _NotesField(
                      initial: s.notes,
                      onChanged: (v) => c.update((x) => x.copyWith(notes: v)),
                    ),
                  ],
                ),
        ),
        if (stage.guidanceOnly)
          const StageNote(
            'الصلح توجيهات فقط: لا مستندات ولا تحليل ولا خصم من الرصيد. تجد التوجيهات في صفحة المرحلة.',
            tone: Tone.gold,
            icon: LucideIcons.handshake,
          )
        else ...[
          fieldLabel('مستندات المرحلة'),
          for (final r in [...s.requirements, const StageRequirement(key: 'other', label: 'مستند آخر')])
            RequirementTile(
              key: Key('req-${r.key}'),
              requirement: r,
              files: s.filesFor(r.key),
              uploaded: s.uploaded,
              failedId: s.failedDocumentId,
              picking: s.picking,
              optionalNote: r.key == 'medical_record' ? 'إن لم يكن في مستندات المراحل السابقة' : null,
              onAttach: (source) => attach(source, r.key),
              onRemove: c.removeDocument,
            ),
          if (s.picking) const LinearProgressIndicator(),
          const SizedBox(height: 8),
          const StageNote(
            'تُحلَّل المرحلة ويُعَدّ ردّها بصيغتها مثل قضية جديدة، وتُحتسب من رصيدك بالقدر نفسه، ثم تُرسل للمحامي للاعتماد.',
            tone: Tone.amber,
            icon: LucideIcons.coins,
          ),
        ],
      ],
    );
  }
}

/// «ما الجديد في هذه المرحلة؟», typed or dictated (the mic beside the label).
class _NotesField extends StatefulWidget {
  const _NotesField({required this.initial, required this.onChanged});
  final String initial;
  final ValueChanged<String> onChanged;

  @override
  State<_NotesField> createState() => _NotesFieldState();
}

class _NotesFieldState extends State<_NotesField> {
  late final _text = TextEditingController(text: widget.initial);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => Column(
    crossAxisAlignment: CrossAxisAlignment.stretch,
    children: [
      Row(
        children: [
          Expanded(child: fieldLabel('ما الجديد في هذه المرحلة؟ (اختياري)')),
          DictationButton(controller: _text, onChanged: widget.onChanged),
        ],
      ),
      TextFormField(
        key: const Key('stage-notes'),
        controller: _text,
        maxLength: 8000,
        minLines: 3,
        maxLines: 8,
        onChanged: widget.onChanged,
        decoration: const InputDecoration(hintText: 'مثل: طلب المحقق إفادة ثانية بعد ورود تقرير اللجنة…', helperText: 'دون اسم المريض أو هويته أو رقم جواله.'),
      ),
    ],
  );
}
