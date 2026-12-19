import 'package:dl_core/security/screen_guard.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:go_router/go_router.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../../../core/theme/consent_theme.dart';
import '../../../l10n/app_localizations.dart';
import '../../consents/domain/consent_models.dart';
import '../../consents/presentation/consent_routes.dart';
import '../../patients/presentation/patient_providers.dart';
import '../domain/wizard_state.dart';
import 'steps/patient_step.dart';
import 'steps/procedures_step.dart';
import 'steps/questions_step.dart';
import 'steps/review_step.dart';
import 'steps/type_step.dart';
import 'widgets/wizard_widgets.dart';
import 'wizard_controller.dart';

/// «إقرار جديد»: patient → type → procedures → questions → layout → review, then the record is created and the
/// preview opens. One step at a time on a phone (back goes to the previous step); on a tablet the steps are listed
/// beside the content. Screenshots are blocked: it shows patient data.
class NewConsentWizardPage extends ConsumerStatefulWidget {
  const NewConsentWizardPage({super.key, this.patientId});

  /// Starts with this patient chosen (from the patient page).
  final String? patientId;

  /// The width from which the steps are listed beside the content and both languages default to side by side.
  static const wideMinWidth = 720.0;

  @override
  ConsumerState<NewConsentWizardPage> createState() => _NewConsentWizardPageState();
}

class _NewConsentWizardPageState extends ConsumerState<NewConsentWizardPage> {
  final _scroll = ScrollController();

  @override
  void initState() {
    super.initState();
    if (widget.patientId case final id?) _preselect(id);
  }

  @override
  void dispose() {
    _scroll.dispose();
    super.dispose();
  }

  Future<void> _preselect(String id) async {
    try {
      final p = await ref.read(patientRepositoryProvider).get(id);
      if (!mounted) return;
      final wizard = ref.read(newConsentWizardProvider.notifier);
      if (ref.read(newConsentWizardProvider).patient == null) {
        wizard.selectPatient(p);
        wizard.next();
      }
    } on Object {
      // The patient step stays open for a search.
    }
  }

  Future<void> _primary() async {
    final wizard = ref.read(newConsentWizardProvider.notifier);
    final state = ref.read(newConsentWizardProvider);
    if (!state.isLast) {
      wizard.next();
      _toTop();
      return;
    }
    final created = await wizard.submit();
    if (created != null && mounted) context.pushReplacement(ConsentRoutes.preview(created.id));
  }

  void _toTop() {
    if (_scroll.hasClients) _scroll.jumpTo(0);
  }

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final state = ref.watch(newConsentWizardProvider);
    final wizard = ref.read(newConsentWizardProvider.notifier);
    // The width the page actually gets (split screen included) picks the tablet layout and the default language layout.
    void useWidth(bool wide) {
      if (state.defaultLayout != (wide ? LanguageLayout.sideBySide : LanguageLayout.sequential)) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) wizard.setDefaultLayout(wide: wide);
        });
      }
    }

    ref.listen(newConsentWizardProvider.select((s) => s.step), (_, _) => _toTop());

    final content = SingleChildScrollView(
      controller: _scroll,
      padding: const EdgeInsets.fromLTRB(16, 14, 16, 24),
      // Full width up to 720 (a fixed width under Center's loose constraints, clamped to the screen).
      child: Center(
        child: SizedBox(
          width: 720,
          child: KeyedSubtree(
            key: Key('wizard-step-${state.step.name}'),
            child: switch (state.step) {
              WizardStep.patient => const PatientStep(),
              WizardStep.type => const TypeStep(),
              WizardStep.procedures => const ProceduresStep(),
              WizardStep.questions => const QuestionsStep(),
              WizardStep.layout => const LayoutStep(),
              WizardStep.review => const ReviewStep(),
            },
          ),
        ),
      ),
    );

    return PopScope(
      canPop: state.isFirst,
      onPopInvokedWithResult: (didPop, _) {
        if (!didPop) wizard.back();
      },
      child: ScreenGuard(
        child: Scaffold(
          appBar: AppBar(
            title: Text(l10n.wizardTitle),
            bottom: PreferredSize(
              preferredSize: const Size.fromHeight(34),
              child: _Progress(state: state),
            ),
          ),
          body: SafeArea(
            child: LayoutBuilder(
              builder: (context, constraints) {
                final wide = constraints.maxWidth >= NewConsentWizardPage.wideMinWidth;
                useWidth(wide);
                if (!wide) return content;
                return Row(
                  crossAxisAlignment: CrossAxisAlignment.stretch,
                  children: [
                    SizedBox(width: 250, child: _StepList(state: state)),
                    VerticalDivider(width: 1, color: AppColors.line),
                    Expanded(child: content),
                  ],
                );
              },
            ),
          ),
          bottomNavigationBar: _NavBar(state: state, onBack: wizard.back, onPrimary: _primary),
        ),
      ),
    );
  }
}

/// «الخطوة ٢ من ٦ · النوع» and a bar.
class _Progress extends StatelessWidget {
  const _Progress({required this.state});

  final WizardState state;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final total = state.steps.length;
    final current = state.stepIndex + 1;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 0, 16, 8),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          Text(
            '${l10n.wizardStepOf(current, total)} · ${wizardStepLabel(l10n, state.step)}',
            key: const Key('wizard-progress'),
            style: TextStyle(fontSize: 12.5, color: AppColors.muted, fontWeight: FontWeight.w600),
          ),
          const SizedBox(height: 6),
          ClipRRect(
            borderRadius: BorderRadius.circular(99),
            child: LinearProgressIndicator(value: current / total, minHeight: 5, backgroundColor: BrandColors.soft),
          ),
        ],
      ),
    );
  }
}

/// The tablet's list of steps: done, current, and the ones that can't be opened yet.
class _StepList extends ConsumerWidget {
  const _StepList({required this.state});

  final WizardState state;

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final l10n = AppLocalizations.of(context);
    return ListView(
      key: const Key('wizard-step-list'),
      padding: const EdgeInsets.symmetric(vertical: 12, horizontal: 8),
      children: [
        for (final (i, step) in state.steps.indexed)
          Builder(
            builder: (context) {
              final current = step == state.step;
              final open = state.canOpen(step);
              final done = i < state.stepIndex && state.isValid(step);
              return ListTile(
                key: Key('wizard-rail-${step.name}'),
                selected: current,
                enabled: open,
                selectedTileColor: BrandColors.soft,
                shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
                onTap: () => ref.read(newConsentWizardProvider.notifier).goTo(step),
                leading: CircleAvatar(
                  radius: 14,
                  backgroundColor: current || done ? BrandColors.primary : AppColors.bg2,
                  child: done
                      ? Icon(LucideIcons.check, size: 15, color: BrandColors.onPrimary)
                      : Text(
                          '${i + 1}',
                          style: TextStyle(fontSize: 12, fontWeight: FontWeight.w800, color: current ? BrandColors.onPrimary : AppColors.ink2),
                        ),
                ),
                title: Text(wizardStepLabel(l10n, step), style: TextStyle(fontWeight: current ? FontWeight.w800 : FontWeight.w600)),
              );
            },
          ),
      ],
    );
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.state, required this.onBack, required this.onPrimary});

  final WizardState state;
  final VoidCallback onBack;
  final VoidCallback onPrimary;

  @override
  Widget build(BuildContext context) {
    final l10n = AppLocalizations.of(context);
    final rtl = Directionality.of(context) == TextDirection.rtl;
    return Material(
      color: AppColors.surface,
      elevation: 6,
      child: SafeArea(
        top: false,
        child: Padding(
          padding: const EdgeInsets.fromLTRB(16, 10, 16, 10),
          child: Row(
            children: [
              if (!state.isFirst) ...[
                OutlinedButton.icon(
                  key: const Key('wizard-back'),
                  onPressed: state.submitting ? null : onBack,
                  icon: Icon(rtl ? LucideIcons.arrowRight : LucideIcons.arrowLeft, size: 18),
                  label: Text(l10n.wizardBack),
                ),
                const SizedBox(width: 10),
              ],
              Expanded(
                child: FilledButton.icon(
                  key: Key(state.isLast ? 'wizard-create' : 'wizard-next'),
                  onPressed: state.submitting ? null : onPrimary,
                  icon: state.submitting
                      ? const SizedBox(width: 18, height: 18, child: CircularProgressIndicator(strokeWidth: 2.2, color: Colors.white))
                      : Icon(state.isLast ? LucideIcons.fileCheck : (rtl ? LucideIcons.arrowLeft : LucideIcons.arrowRight), size: 18),
                  label: Text(state.isLast ? (state.submitting ? l10n.wizardCreating : l10n.wizardCreate) : l10n.wizardNext),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}
