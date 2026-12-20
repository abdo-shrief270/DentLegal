import 'package:dentlegal/features/cases/data/fake_cases_repository.dart';
import 'package:dentlegal/features/cases/domain/case_models.dart';
import 'package:dentlegal/features/cases/presentation/cases_providers.dart';
import 'package:dentlegal/features/cases/presentation/new_stage_page.dart';
import 'package:dentlegal/features/cases/presentation/widgets/case_stages_card.dart';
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
        repo.addStage(readyId, NewStageInput(stage: CaseStage.statement, receivedOn: DateTime(2026, 12, 1))),
        throwsA(isA<ApiError>().having((e) => e.status, 'status', 409)),
      );
      await expectLater(
        repo.addStage(approvedId, NewStageInput(stage: CaseStage.defenseMemo, receivedOn: DateTime(2026, 12, 1))),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'stage_template_pending')),
      );

      final stage = await repo.addStage(approvedId, NewStageInput(stage: CaseStage.statement, receivedOn: DateTime(2026, 12, 1), notes: 'طلب إفادة ثانية.'));
      expect(stage.rootCaseId, approvedId);
      expect(stage.status, CaseStatus.draft);

      final root = await repo.getCase(approvedId);
      expect(root.stages.map((s) => s.id), [approvedId, stage.id]);
      expect(root.latestStage?.id, stage.id);
      expect(root.canAddStage, isFalse, reason: 'the new stage is not approved yet');
      expect((await repo.listCases()).where((c) => c.id == stage.id), isEmpty);

      await expectLater(
        repo.addStage(approvedId, NewStageInput(stage: CaseStage.statement, receivedOn: DateTime(2026, 12, 2))),
        throwsA(isA<ApiError>().having((e) => e.status, 'status', 409)),
      );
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

    testWidgets('an approved case offers «إضافة مرحلة» and «تسجيل النتيجة»', (tester) async {
      final repo = _Cases();
      final c = await tester.runAsync(() => repo.getCase(approvedId));
      await pump(
        tester,
        repo,
        Scaffold(
          body: SingleChildScrollView(child: CaseStagesCard(dentalCase: c!)),
        ),
      );

      expect(find.byKey(const Key('record-outcome')), findsOneWidget);
      await tester.tap(find.byKey(const Key('add-stage')));
      await tester.pumpAndSettle();
      expect(find.text('new stage $approvedId'), findsOneWidget);
    });

    testWidgets('a new stage (dated today by default) needs documents or some notes, then starts its analysis', (tester) async {
      final repo = _Cases();
      await pump(tester, repo, const NewStagePage(caseId: approvedId));

      FilledButton submit() => tester.widget<FilledButton>(find.byKey(const Key('submit-stage')));
      expect(submit().onPressed, isNull);

      expect(find.text('بانتظار النموذج'), findsNWidgets(CaseStage.values.length - 1), reason: 'only the statement template is ready');
      await tester.enterText(find.byKey(const Key('stage-notes')), 'قصير');
      await tester.pump();
      expect(submit().onPressed, isNull, reason: 'no documents and too few notes');
      await tester.enterText(find.byKey(const Key('stage-notes')), 'طلبت الجهة إفادة إضافية عن الزيارة الثانية.');
      await tester.pump();
      expect(submit().onPressed, isNotNull);

      await tester.tap(find.byKey(const Key('submit-stage')));
      await tester.pump(const Duration(seconds: 2));
      await tester.pumpAndSettle();

      expect(repo.started, hasLength(1));
      expect(find.text('progress ${repo.started.single}'), findsOneWidget);
      expect((await tester.runAsync(() => repo.getCase(repo.started.single)))!.rootCaseId, approvedId);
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
