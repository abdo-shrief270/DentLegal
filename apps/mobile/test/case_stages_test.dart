import 'package:dentlegal/features/cases/data/fake_cases_repository.dart';
import 'package:dentlegal/features/cases/domain/case_models.dart';
import 'package:dentlegal/features/cases/presentation/cases_providers.dart';
import 'package:dentlegal/features/cases/presentation/new_stage_page.dart';
import 'package:dentlegal/features/cases/presentation/widgets/case_journey.dart';
import 'package:dentlegal/features/cases/presentation/widgets/journey_stepper.dart';
import 'package:dentlegal/features/cases/presentation/widgets/gaps_sheet.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// Stages within one case, the case outcome and the draft's «(…)» gaps, against the fake repository. Synthetic data only.
void main() {
  const approvedId = 'c-0131';
  const readyId = 'c-0152';

  group('fake repository', () {
    test('a stage follows an approved stage only, and the list keeps showing the first stage', () async {
      final repo = _Cases();

      await expectLater(
        repo.addStage(readyId, NewStageInput(stage: CaseStage.investigationStatement, receivedOn: DateTime(2026, 12, 1))),
        throwsA(isA<ApiError>().having((e) => e.status, 'status', 409)),
      );

      final stage = await repo.addStage(
        approvedId,
        NewStageInput(
          stage: CaseStage.investigationStatement,
          receivedOn: DateTime(2026, 12, 1),
          notes: 'طلب إفادة ثانية.',
          stageData: const {'investigation_date': '2026-12-03'},
        ),
      );
      expect(stage.stageData, {'investigation_date': '2026-12-03'});
      expect(stage.requirements.first.key, 'summons');
      expect(stage.rootCaseId, approvedId);
      expect(stage.status, CaseStatus.draft);

      final root = await repo.getCase(approvedId);
      expect(root.stages.map((s) => s.id), [approvedId, stage.id]);
      expect(root.latestStage?.id, stage.id);
      expect(root.canAddStage, isFalse, reason: 'the new stage is not approved yet');
      expect((await repo.listCases()).where((c) => c.id == stage.id), isEmpty);

      await expectLater(
        repo.addStage(approvedId, NewStageInput(stage: CaseStage.courtMemo, receivedOn: DateTime(2026, 12, 2))),
        throwsA(isA<ApiError>().having((e) => e.status, 'status', 409)),
      );
    });

    test('a settlement is guidance only: no analysis, and the next stage or the outcome needs no approval', () async {
      final repo = FakeCasesRepository(currentProfile: () => null);
      final settlement = await repo.addStage(approvedId, const NewStageInput(stage: CaseStage.settlement));
      expect(settlement.guidanceOnly, isTrue);
      expect(settlement.canUploadDocuments, isFalse);
      expect(settlement.nextStages, [CaseStage.courtMemo]);
      expect(settlement.outcomeOptions.first, CaseOutcome.settled);
      await expectLater(repo.startAnalysis(settlement.id), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'stage_guidance_only')));
      expect(settlement.canAddStage, isTrue);
      expect(settlement.canRecordOutcome, isTrue);
    });

    test('the outcome is stored on the first stage and can be cleared', () async {
      final repo = _Cases();

      await repo.recordOutcome(approvedId, CaseOutcome.dismissed, note: ' حُفظت الشكوى ');
      final c = await repo.getCase(approvedId);
      expect(c.outcome?.outcome, CaseOutcome.dismissed);
      expect(c.outcome?.note, 'حُفظت الشكوى');

      await repo.recordOutcome(approvedId, null);
      expect((await repo.getCase(approvedId)).outcome, isNull);
    });

    test('filling a gap writes it into the draft and removes it from the list', () async {
      final repo = _Cases();

      final draft = await repo.getDraft(readyId);
      expect(draft.gaps, hasLength(1));
      expect(draft.canFillGaps, isTrue);

      final filled = await repo.fillGaps(readyId, {draft.gaps.single: '2026-10-01'});
      expect(filled.gaps, isEmpty);
      expect(filled.sections.first.paragraphs.first.text, contains('بتاريخ 2026-10-01'));
    });
  });

  group('screens', () {
    Future<void> pump(WidgetTester tester, _Cases repo, Widget home) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final router = GoRouter(
        routes: [
          GoRoute(path: '/', builder: (_, _) => home),
          GoRoute(path: '/cases/:id/stages/new', builder: (_, s) => Text('new stage ${s.pathParameters['id']}')),
          GoRoute(path: '/cases/:id/processing', builder: (_, s) => Text('progress ${s.pathParameters['id']}')),
          GoRoute(path: '/cases/:id', builder: (_, s) => Text('case ${s.pathParameters['id']}')),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [casesRepositoryProvider.overrideWithValue(repo)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
    }

    testWidgets('the history offers «إضافة مرحلة» and the outcome once the stage is approved', (tester) async {
      final repo = _Cases();
      final c = await tester.runAsync(() => repo.getCase(approvedId));
      await pump(
        tester,
        repo,
        Scaffold(
          body: SingleChildScrollView(
            child: Column(
              children: [
                JourneyStepper(stages: c!.stages),
                StageHistory(dentalCase: c),
              ],
            ),
          ),
        ),
      );

      expect(find.byKey(const Key('journey')), findsOneWidget);
      expect(find.textContaining(RegExp('[0-9٠-٩]+ *:')), findsNothing, reason: 'stages are never numbered');
      expect(find.byKey(const Key('record-outcome')), findsOneWidget);
      await tester.tap(find.byKey(const Key('add-stage')));
      await tester.pumpAndSettle();
      expect(find.text('new stage $approvedId'), findsOneWidget);
    });

    testWidgets('a new stage: the group, then the step, then its tasks; it starts its analysis', (tester) async {
      final repo = _Cases();
      await tester.runAsync(() => repo.getCase(approvedId));
      await pump(tester, repo, const NewStagePage(caseId: approvedId));

      await tester.tap(find.byKey(const Key('group-court')));
      await tester.pumpAndSettle();
      expect(find.text('القضاء والاعتراض: أي خطوة بالتحديد؟'), findsOneWidget);
      await tester.tap(find.byKey(const Key('stage-courtMemo')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('pick-stage')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('stage-next')));
      await tester.pumpAndSettle();

      FilledButton submit() => tester.widget<FilledButton>(find.byKey(const Key('submit-stage')));
      expect(submit().onPressed, isNull, reason: 'the claim sheet is required');
      expect(find.text('أكمل المهام المتبقية (1)'), findsOneWidget, reason: 'the body and reference carry over from the case');
      await tester.enterText(find.byKey(const Key('stage-reference')), ' ');
      await tester.pump();
      expect(find.text('أكمل المهام المتبقية (2)'), findsOneWidget);
      await tester.enterText(find.byKey(const Key('stage-authority')), 'المحكمة العامة بجدة');
      await tester.enterText(find.byKey(const Key('stage-reference')), '5512/1448');
      await tester.pump();
      expect(find.text('أكمل المهام المتبقية (1)'), findsOneWidget);

      await tester.ensureVisible(find.byKey(const Key('attach-claim')));
      await tester.tap(find.byKey(const Key('attach-claim')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('ملف PDF'));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect(submit().onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('submit-stage')));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(repo.started, hasLength(1));
      expect(find.text('progress ${repo.started.single}'), findsOneWidget);
      final created = (await tester.runAsync(() => repo.getCase(repo.started.single)))!;
      expect(created.rootCaseId, approvedId);
      expect(created.stage, CaseStage.courtMemo);
      expect(created.authority, 'المحكمة العامة بجدة');
    });

    testWidgets('a settlement shows its guidance and closes the case when settled', (tester) async {
      final repo = _Cases();
      final settlement = (await tester.runAsync(() => repo.addStage(approvedId, const NewStageInput(stage: CaseStage.settlement))))!;
      await pump(
        tester,
        repo,
        Scaffold(
          body: SingleChildScrollView(child: SettlementGuidance(dentalCase: settlement)),
        ),
      );

      expect(find.text('لا تحتاج هذه المرحلة بيانات'), findsOneWidget);
      await tester.ensureVisible(find.byKey(const Key('settled')));
      await tester.tap(find.byKey(const Key('settled')));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();
      expect((await tester.runAsync(() => repo.getCase(approvedId)))!.outcome?.outcome, CaseOutcome.settled);
    });

    testWidgets('the dentist fills the «(…)» gaps from the draft page card', (tester) async {
      final repo = _Cases();
      final draft = await tester.runAsync(() => repo.getDraft(readyId));
      await pump(
        tester,
        repo,
        Scaffold(
          body: GapsCard(caseId: readyId, draft: draft!),
        ),
      );

      expect(find.text('بيانات ناقصة (1)'), findsOneWidget);
      await tester.tap(find.byKey(const Key('fill-gaps')));
      await tester.pumpAndSettle();
      await tester.enterText(find.byKey(const Key('gap-0')), ' 2026-10-01 ');
      await tester.tap(find.byKey(const Key('save-gaps')));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(
        find.byType(SnackBar),
        findsNothing,
        reason: tester.widgetList<Text>(find.descendant(of: find.byType(SnackBar), matching: find.byType(Text))).map((t) => t.data).join(),
      );
      expect(repo.fills.single.values.single, '2026-10-01');
      expect(find.byType(GapsSheet), findsNothing);
    });
  });
}

class _Cases extends FakeCasesRepository {
  _Cases() : super(currentProfile: () => null);
  final started = <String>[];
  final fills = <Map<DraftGap, String>>[];

  @override
  Future<void> startAnalysis(String caseId) async => started.add(caseId);

  @override
  Future<CaseDraft> fillGaps(String caseId, Map<DraftGap, String> values) {
    fills.add(values);
    return super.fillGaps(caseId, values);
  }
}
