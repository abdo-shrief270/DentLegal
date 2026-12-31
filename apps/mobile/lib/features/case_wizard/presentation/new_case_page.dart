import 'package:dl_core/theme/app_colors.dart';
import 'package:dl_core/utils/dates.dart';
import 'package:dl_core/widgets/app_card.dart';
import 'package:dl_core/widgets/tone_badge.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/widgets/dictation_button.dart';
import '../../cases/domain/case_models.dart';
import '../domain/document_picker.dart';
import '../../cases/domain/case_stages.dart';
import '../../cases/presentation/case_labels.dart';
import '../../cases/presentation/widgets/journey_stepper.dart';
import '../../cases/presentation/widgets/stage_picker.dart';
import '../../cases/presentation/widgets/stage_tasks.dart';
import 'wizard_controller.dart';

/// «قضية جديدة»: the stage the complaint is at (group cards, then the group's stages), its requirements as a task
/// list, then the review. A settlement asks for no documents and starts no analysis.
class NewCasePage extends ConsumerWidget {
  const NewCasePage({super.key});

  static const _stepTitles = ['', 'المرحلة', 'المتطلبات', 'المراجعة والإرسال'];

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(wizardControllerProvider);
    final c = ref.read(wizardControllerProvider.notifier);

    Future<void> submit() async {
      try {
        final id = await c.submit();
        if (!context.mounted) return;
        context.pushReplacement(s.guidanceOnly ? '/cases/$id' : '/cases/$id/processing');
      } on Object catch (e) {
        // ApiError and AuthException carry a message that is safe to show.
        if (context.mounted) ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(e.toString())));
      }
    }

    final first = s.created ? 2 : 1;
    return PopScope(
      canPop: s.step == 1,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) c.back();
      },
      child: Scaffold(
        appBar: AppBar(
          title: Column(
            children: [
              const Text('قضية جديدة'),
              Text(
                'الخطوة ${s.step} من ${WizardState.steps} · ${_stepTitles[s.step]}',
                style: TextStyle(fontSize: 12, color: AppColors.muted, fontWeight: FontWeight.w500),
              ),
            ],
          ),
          leading: IconButton(icon: const Icon(LucideIcons.chevronRight), tooltip: 'رجوع', onPressed: () => s.step == 1 ? context.pop() : c.back()),
        ),
        body: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
              child: Row(
                children: [
                  for (var i = 1; i <= WizardState.steps; i++)
                    Expanded(
                      child: Container(
                        height: 4,
                        margin: const EdgeInsets.symmetric(horizontal: 2),
                        decoration: BoxDecoration(color: i <= s.step ? AppColors.teal600 : AppColors.line2, borderRadius: BorderRadius.circular(4)),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: switch (s.step) {
                1 => const _StepStage(),
                2 => const _StepRequirements(),
                _ => const _StepReview(),
              },
            ),
          ],
        ),
        bottomNavigationBar: SafeArea(
          child: Padding(
            padding: const EdgeInsets.all(16),
            child: Row(
              children: [
                if (s.step > first) ...[OutlinedButton(onPressed: c.back, child: const Text('السابق')), const SizedBox(width: 10)],
                Expanded(
                  child: s.step < WizardState.steps
                      ? FilledButton(
                          key: const Key('wizard-next'),
                          onPressed: s.stepValid ? c.next : null,
                          child: Text(s.step == 2 && s.tasksLeft > 0 ? 'أكمل المهام المتبقية (${s.tasksLeft})' : 'التالي'),
                        )
                      : FilledButton.icon(
                          key: const Key('wizard-submit'),
                          onPressed: s.stepValid && !s.submitting ? submit : null,
                          icon: Icon(s.created && !s.submitting ? LucideIcons.refreshCw : (s.guidanceOnly ? LucideIcons.check : LucideIcons.sparkles)),
                          label: Text(switch ((s.submitting, s.created)) {
                            (true, false) => 'جارٍ الإنشاء…',
                            (true, true) => 'جارٍ رفع المستندات…',
                            (false, true) => 'إعادة المحاولة',
                            (false, false) => s.guidanceOnly ? 'إنشاء القضية' : 'إنشاء القضية وبدء التحليل',
                          }),
                        ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _StepStage extends ConsumerWidget {
  const _StepStage();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(wizardControllerProvider);
    final c = ref.read(wizardControllerProvider.notifier);
    final stage = s.stage;
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        Text('ما نوع المرحلة التي أنت فيها؟', style: Theme.of(context).textTheme.titleMedium),
        Text('يطلب التطبيق ما تحتاجه هذه المرحلة فقط.', style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
        const SizedBox(height: 10),
        StageGroupCards(selected: stage, onPick: c.pickStage),
        if (stage != null) ...[
          const SizedBox(height: 4),
          ChoiceRow(
            key: const Key('picked-stage'),
            title: stage.label,
            hint: stage.group.ends,
            selected: true,
            leading: StageDot(icon: stage.group.icon, color: stage.group.tone.colors.$2, filled: true, size: 32),
          ),
          if (stage.guidanceOnly)
            const StageNote(
              'الصلح لا يحتاج مستندات ولا تحليلًا ولا يُخصم من رصيدك: نعرض لك توجيهات الجلسة ثم تسجّل بماذا انتهت.',
              tone: Tone.gold,
              icon: LucideIcons.handshake,
            ),
        ],
      ],
    );
  }
}

class _StepRequirements extends ConsumerWidget {
  const _StepRequirements();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(wizardControllerProvider);
    final c = ref.read(wizardControllerProvider.notifier);
    final stage = s.stage!;
    final locked = s.created;

    String stageSummary() {
      if (stage.guidanceOnly) {
        final day = DateTime.tryParse(s.stageData['session_date'] ?? '');
        return day == null ? 'اختياري' : AppDates.gregorian(day);
      }
      return s.stageDataDone ? [s.authority.trim(), s.complaintNo.trim()].join(' · ') : '${stage.commonLabels.$1} و${stage.commonLabels.$2} والتاريخ';
    }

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
          subtitle: stageSummary(),
          open: s.openTask == 'stage' && !locked,
          onToggle: () => c.toggleTask('stage'),
          child: locked
              ? null
              : StageDataForm(
                  stage: stage,
                  authority: s.authority,
                  referenceNo: s.complaintNo,
                  receivedOn: s.receivedOn,
                  data: s.stageData,
                  onAuthority: (v) => c.update((x) => x.copyWith(authority: v)),
                  onReference: (v) => c.update((x) => x.copyWith(complaintNo: v)),
                  onReceivedOn: (d) => c.update((x) => x.copyWith(receivedOn: d)),
                  onField: c.setStageField,
                ),
        ),
        TaskCard(
          key: const Key('task-case'),
          done: s.caseDetailsDone,
          title: 'بيانات العملية والمريض',
          subtitle: s.caseDetailsDone
              ? [s.procedure.trim(), if (s.procedureDate != null) AppDates.gregorian(s.procedureDate!), s.patientCode.trim()].join(' · ')
              : 'العنوان والإجراء ورمز المريض والوقائع',
          open: s.openTask == 'case' && !locked,
          onToggle: () => c.toggleTask('case'),
          child: locked ? null : const _CaseDetailsForm(),
        ),
        if (stage.guidanceOnly)
          const StageNote('لا يحتاج الصلح مستندات. بعد الإنشاء تجد توجيهات الجلسة في صفحة القضية.', tone: Tone.gold, icon: LucideIcons.handshake)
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
              onAttach: (source) => attach(source, r.key),
              onRemove: c.removeDocument,
            ),
          if (s.picking) const LinearProgressIndicator(),
          Text('بالقدر اللازم للدفاع فقط. تُرفع المستندات مشفّرة.', style: TextStyle(fontSize: 12, color: AppColors.muted)),
        ],
      ],
    );
  }
}

class _CaseDetailsForm extends ConsumerWidget {
  const _CaseDetailsForm();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(wizardControllerProvider);
    final c = ref.read(wizardControllerProvider.notifier);
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        fieldLabel('عنوان مختصر للقضية'),
        TextFormField(
          key: const Key('case-title'),
          initialValue: s.title,
          onChanged: (v) => c.update((s) => s.copyWith(title: v)),
          decoration: const InputDecoration(hintText: 'مثال: تنميل بعد زراعة سن'),
        ),
        fieldLabel('الإجراء الطبي محل الشكوى'),
        TextFormField(
          key: const Key('case-procedure'),
          initialValue: s.procedure,
          onChanged: (v) => c.update((s) => s.copyWith(procedure: v)),
        ),
        Row(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  fieldLabel('تاريخ الإجراء'),
                  StageDateField(
                    value: s.procedureDate,
                    onPick: (d) => c.update((s) => s.copyWith(procedureDate: d)),
                  ),
                ],
              ),
            ),
            const SizedBox(width: 10),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  fieldLabel('رمز المريض'),
                  Directionality(
                    textDirection: TextDirection.ltr,
                    child: TextFormField(
                      key: const Key('case-patient'),
                      initialValue: s.patientCode,
                      onChanged: (v) => c.update((s) => s.copyWith(patientCode: v)),
                      decoration: const InputDecoration(hintText: 'P-0000'),
                    ),
                  ),
                ],
              ),
            ),
          ],
        ),
        const SizedBox(height: 10),
        const StageNote('لا تُدخل اسم المريض أو هويته — يكفي رمز داخلي من ملفك. نحمي الخصوصية من البداية.', icon: LucideIcons.lock),
        const _FactsField(),
        fieldLabel('نوع المطالبة'),
        Wrap(
          spacing: 8,
          children: [
            for (final claim in ClaimType.values)
              ChoiceChip(
                label: Text(claim.label),
                selected: s.claimType == claim,
                onSelected: (_) => c.update((s) => s.copyWith(claimType: claim)),
              ),
          ],
        ),
      ],
    );
  }
}

/// «ملخص ما ورد في الشكوى», typed or dictated (the mic beside the label).
class _FactsField extends ConsumerStatefulWidget {
  const _FactsField();

  @override
  ConsumerState<_FactsField> createState() => _FactsFieldState();
}

class _FactsFieldState extends ConsumerState<_FactsField> {
  late final _text = TextEditingController(text: ref.read(wizardControllerProvider).facts);

  @override
  void dispose() {
    _text.dispose();
    super.dispose();
  }

  void _changed(String v) => ref.read(wizardControllerProvider.notifier).update((s) => s.copyWith(facts: v));

  @override
  Widget build(BuildContext context) {
    final containsIdentifier = ref.watch(wizardControllerProvider.select((s) => s.factsContainIdentifier));
    return Column(
      crossAxisAlignment: CrossAxisAlignment.stretch,
      children: [
        Row(
          children: [
            Expanded(child: fieldLabel('ملخص ما ورد في الشكوى')),
            DictationButton(controller: _text, onChanged: _changed),
          ],
        ),
        TextFormField(
          key: const Key('case-facts'),
          controller: _text,
          minLines: 4,
          maxLines: 8,
          onChanged: _changed,
          decoration: InputDecoration(
            hintText: 'اكتب الوقائع كما وردت في الشكوى وما حدث فعلًا (20 حرفًا على الأقل)',
            errorText: containsIdentifier ? 'يبدو أنك أدخلت رقم هوية أو جوال. استخدم رمز المريض فقط.' : null,
          ),
        ),
      ],
    );
  }
}

class _StepReview extends ConsumerWidget {
  const _StepReview();

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final s = ref.watch(wizardControllerProvider);
    final c = ref.read(wizardControllerProvider.notifier);
    final stage = s.stage!;
    final rows = <(String, String)>[
      ('المرحلة', stage.label),
      if (!stage.guidanceOnly) (stage.commonLabels.$1, s.authority),
      ('العنوان', s.title),
      ('الإجراء', s.procedure),
      ('رمز المريض', s.patientCode),
      ('المطالبة', s.claimType.label),
      if (!stage.guidanceOnly) ('المستندات', '${s.documents.length} مستندات، تُرفع مشفّرة عند الإنشاء'),
    ];
    return ListView(
      padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
      children: [
        if (s.created && !s.submitting && s.pendingUploads > 0)
          Padding(
            padding: const EdgeInsets.only(bottom: 12),
            child: StageNote(
              'أُنشئت القضية، وتعذّر رفع ${s.pendingUploads == 1 ? 'مستند واحد' : '${s.pendingUploads} مستندات'} بسبب الاتصال. '
              'اضغط «إعادة المحاولة» عند تحسّن الشبكة؛ لن تُنشأ قضية جديدة ولن يُعاد رفع ما اكتمل.',
              tone: Tone.amber,
              icon: LucideIcons.cloudAlert,
            ),
          ),
        AppCard(
          child: Column(
            children: [
              for (final (label, value) in rows)
                Padding(
                  padding: const EdgeInsets.symmetric(vertical: 6),
                  child: Row(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      SizedBox(
                        width: 92,
                        child: Text(label, style: TextStyle(fontSize: 12.5, color: AppColors.muted)),
                      ),
                      Expanded(
                        child: Text(value, style: const TextStyle(fontWeight: FontWeight.w600, fontSize: 13.5)),
                      ),
                    ],
                  ),
                ),
            ],
          ),
        ),
        const SizedBox(height: 8),
        CheckboxListTile(
          key: const Key('confirm-accuracy'),
          value: s.confirmAccuracy,
          onChanged: (v) => c.update((s) => s.copyWith(confirmAccuracy: v!)),
          contentPadding: EdgeInsets.zero,
          controlAffinity: ListTileControlAffinity.leading,
          title: const Text('أقر بصحة المعلومات المدخلة وأن المستندات صادرة عن منشأتي.', style: TextStyle(fontSize: 13.5)),
        ),
        if (!stage.guidanceOnly) ...[
          CheckboxListTile(
            key: const Key('confirm-processing'),
            value: s.confirmProcessing,
            onChanged: (v) => c.update((s) => s.copyWith(confirmProcessing: v!)),
            contentPadding: EdgeInsets.zero,
            controlAffinity: ListTileControlAffinity.leading,
            title: const Text('أوافق على المعالجة الآلية للمستندات بعد إخفاء البيانات التعريفية للمريض.', style: TextStyle(fontSize: 13.5)),
          ),
          const StageNote(
            'بعد الإنشاء يبدأ التحليل الذكي فورًا، وتصلك مسودة الرد بصيغة هذه المرحلة مع المصادر خلال دقائق.',
            tone: Tone.violet,
            icon: LucideIcons.sparkles,
          ),
        ] else
          const StageNote('الصلح توجيهات فقط: لا تحليل ولا خصم من الرصيد.', tone: Tone.gold, icon: LucideIcons.handshake),
      ],
    );
  }
}
