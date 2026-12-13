import 'package:dentlegal/features/cases/data/fake_cases_repository.dart';
import 'package:dentlegal/features/cases/domain/case_models.dart';
import 'package:dentlegal/features/cases/presentation/cases_providers.dart';
import 'package:dentlegal/features/cases/presentation/widgets/case_action_card.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// A case saved with its files whose analysis never started (on the web, the start request used to crash) can be
/// started from its details card. Synthetic data only.
void main() {
  testWidgets('a draft case offers «بدء التحليل», which starts the analysis and opens its progress', (tester) async {
    final repo = _Cases();
    final draft = DentalCase(
      id: 'c-900',
      code: 'DL-2026-0900',
      title: 'قضية تجريبية',
      caseType: CaseType.complaint,
      claimType: ClaimType.unknown,
      authority: 'جهة تجريبية',
      complaintNo: '1/1448',
      receivedOn: DateTime(2026, 12),
      procedure: 'حشوات',
      procedureDate: DateTime(2026, 11),
      patientCode: 'P-0001',
      facts: 'وقائع تجريبية.',
      status: CaseStatus.draft,
      createdAt: DateTime(2026, 12),
      updatedAt: DateTime(2026, 12),
    );
    final router = GoRouter(
      routes: [
        GoRoute(
          path: '/',
          builder: (_, _) => Scaffold(body: CaseActionCard(dentalCase: draft)),
        ),
        GoRoute(path: '/cases/:id/processing', builder: (_, s) => Text('progress ${s.pathParameters['id']}')),
      ],
    );
    await tester.pumpWidget(
      ProviderScope(
        overrides: [casesRepositoryProvider.overrideWithValue(repo)],
        child: MaterialApp.router(routerConfig: router),
      ),
    );

    expect(find.text('لم يبدأ التحليل بعد'), findsOneWidget);
    expect(find.text('التحليل الذكي جارٍ'), findsNothing, reason: 'a draft is not being analysed');

    await tester.tap(find.text('بدء التحليل'));
    await tester.pumpAndSettle();

    expect(
      find.byType(SnackBar),
      findsNothing,
      reason: tester.widgetList<Text>(find.descendant(of: find.byType(SnackBar), matching: find.byType(Text))).map((t) => t.data).join(),
    );
    expect(repo.started, ['c-900']);
    expect(find.text('progress c-900'), findsOneWidget);
  });
}

class _Cases extends FakeCasesRepository {
  _Cases() : super(currentProfile: () => null);
  final started = <String>[];

  @override
  Future<void> startAnalysis(String caseId) async => started.add(caseId);
}
