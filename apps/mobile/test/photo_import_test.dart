import 'package:dentlegal/features/case_wizard/data/fake_document_picker.dart';
import 'package:dentlegal/features/case_wizard/domain/document_picker.dart';
import 'package:dentlegal/features/case_wizard/presentation/wizard_controller.dart';
import 'package:dentlegal/features/cases/data/fake_cases_repository.dart';
import 'package:dentlegal/features/cases/domain/case_models.dart';
import 'package:dentlegal/features/cases/presentation/cases_providers.dart';
import 'package:dentlegal/features/cases/presentation/new_stage_page.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

/// «استيراد من الاستوديو»: several photos in one pick, each its own document. Synthetic data only.
void main() {
  CaseDocument photo(String name) =>
      CaseDocument(id: 'local-$name', ref: '', name: name, kind: DocumentKind.other, pages: 1, sizeLabel: '1.2 م.ب', isImage: true);

  group('the wizard', () {
    ProviderContainer container(DocumentPicker picker) {
      final c = ProviderContainer(overrides: [documentPickerProvider.overrideWithValue(picker)]);
      addTearDown(c.dispose);
      c.listen(wizardControllerProvider, (_, _) {});
      return c;
    }

    test('each imported photo becomes its own document under the checklist item', () async {
      final picker = _Picker((_, _) => PickResult(documents: [photo('a.jpg'), photo('b.jpg'), photo('c.png')]));
      final c = container(picker);

      final told = await c.read(wizardControllerProvider.notifier).pick(PickSource.photo, requirementKey: 'medical_record');

      final s = c.read(wizardControllerProvider);
      expect(s.documents.map((d) => d.name), ['a.jpg', 'b.jpg', 'c.png']);
      expect(s.filesFor('medical_record'), hasLength(3));
      expect(s.documents.every((d) => d.kind == DocumentKind.medicalRecord), isTrue);
      expect(told, 'تم إرفاق 3 صور.');
      expect(picker.calls.single, (PickSource.photo, maxPhotosPerPick));
    });

    test('a refused photo is reported and the others stay attached', () async {
      final c = container(
        _Picker(
          (_, _) =>
              PickResult(documents: [photo('a.jpg'), photo('b.jpg'), photo('c.jpg')], failures: const [PickFailure('big.jpg', PickFailureReason.tooLarge)]),
        ),
      );

      final told = await c.read(wizardControllerProvider.notifier).pick(PickSource.photo, requirementKey: 'complaint');

      expect(c.read(wizardControllerProvider).filesFor('complaint'), hasLength(3));
      expect(told, 'تم إرفاق 3 صور، وتعذّر إرفاق صورة واحدة: الحجم أكبر من 20 م.ب.');
    });

    test('a pick never goes past the case file limit', () async {
      final picker = _Picker((_, max) => PickResult(documents: [for (var i = 0; i < max; i++) photo('p$i.jpg')]));
      final c = container(picker);
      final wizard = c.read(wizardControllerProvider.notifier);
      wizard.update((s) => s.copyWith(documents: [for (var i = 0; i < 12; i++) photo('old$i.jpg')]));

      await wizard.pick(PickSource.photo);
      expect(picker.calls.single.$2, 3, reason: '15 per case, 12 attached already');
      expect(c.read(wizardControllerProvider).documents, hasLength(maxDocumentsPerCase));

      expect(await wizard.pick(PickSource.photo), 'الحد الأقصى 15 مستندًا لكل قضية.');
      expect(picker.calls, hasLength(1), reason: 'the library does not open when the case is full');
    });

    test('the demo picker imports several photos, capped by the limit', () async {
      final result = await FakeDocumentPicker(photosPerPick: 4).pick(PickSource.photo, max: 3);
      expect(result.documents, hasLength(3));
      expect(result.documents.every((d) => d.isImage && d.kind == DocumentKind.other), isTrue);
      expect(result.skipped, 1);
      expect((await FakeDocumentPicker().pick(PickSource.pdf)).documents, hasLength(1));
    });
  });

  group('the new stage screen', () {
    Future<_Cases> open(WidgetTester tester, DocumentPicker picker) async {
      tester.view.physicalSize = const Size(1080, 2400);
      tester.view.devicePixelRatio = 1;
      addTearDown(tester.view.reset);
      final repo = _Cases();
      final router = GoRouter(
        routes: [
          GoRoute(
            path: '/',
            builder: (_, _) => const NewStagePage(caseId: 'c-0131'),
          ),
          GoRoute(path: '/cases/:id/processing', builder: (_, s) => Text('progress ${s.pathParameters['id']}')),
          GoRoute(path: '/cases/:id', builder: (_, s) => Text('case ${s.pathParameters['id']}')),
        ],
      );
      await tester.pumpWidget(
        ProviderScope(
          overrides: [casesRepositoryProvider.overrideWithValue(repo), documentPickerProvider.overrideWithValue(picker)],
          child: MaterialApp.router(routerConfig: router),
        ),
      );
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('group-court')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('stage-courtMemo')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('pick-stage')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('stage-next')));
      await tester.pumpAndSettle();
      await tester.ensureVisible(find.byKey(const Key('attach-claim')));
      await tester.tap(find.byKey(const Key('attach-claim')));
      await tester.pumpAndSettle();
      return repo;
    }

    String snack(WidgetTester tester) =>
        tester.widgetList<Text>(find.descendant(of: find.byType(SnackBar), matching: find.byType(Text))).map((t) => t.data).join();

    testWidgets('offers «استيراد من الاستوديو» and uploads each photo as its own document', (tester) async {
      final repo = await open(tester, _Picker((_, _) => PickResult(documents: [photo('a.jpg'), photo('b.jpg'), photo('c.jpg')])));

      expect(find.text('استيراد من الاستوديو'), findsOneWidget);
      expect(find.text('من المعرض'), findsNothing);
      await tester.tap(find.byKey(const Key('source-photo')));
      await tester.pumpAndSettle();

      for (final name in ['a.jpg', 'b.jpg', 'c.jpg']) {
        expect(find.textContaining(name), findsOneWidget);
      }
      expect(find.text('3 ملفات'), findsOneWidget);
      expect(snack(tester), 'تم إرفاق 3 صور.');

      await tester.tap(find.byKey(const Key('submit-stage')));
      await tester.pump(const Duration(seconds: 3));
      await tester.pumpAndSettle();
      expect(repo.uploads, ['a.jpg', 'b.jpg', 'c.jpg'], reason: 'one upload per photo, one after the other');
    });

    testWidgets('mixed results: the photos that can be attached are, the rest are explained', (tester) async {
      await open(
        tester,
        _Picker(
          (_, _) => PickResult(
            documents: [photo('a.jpg'), photo('b.jpg')],
            failures: const [PickFailure('big.jpg', PickFailureReason.tooLarge), PickFailure('x.heic', PickFailureReason.unsupported)],
          ),
        ),
      );
      await tester.tap(find.byKey(const Key('source-photo')));
      await tester.pumpAndSettle();

      expect(find.text('2 ملفات'), findsOneWidget);
      expect(snack(tester), 'تم إرفاق صورتين، وتعذّر إرفاق صورتين: الحجم أكبر من 20 م.ب، الصيغة غير مدعومة، اختر JPG أو PNG.');
    });
  });
}

class _Picker implements DocumentPicker {
  _Picker(this.next);
  final PickResult Function(PickSource source, int max) next;
  final calls = <(PickSource, int)>[];

  @override
  Future<PickResult> pick(PickSource source, {int max = maxPhotosPerPick}) async {
    calls.add((source, max));
    return next(source, max);
  }
}

class _Cases extends FakeCasesRepository {
  _Cases() : super(currentProfile: () => null);
  final uploads = <String>[];

  @override
  Future<CaseDocument> uploadDocument(String caseId, CaseDocument doc) {
    uploads.add(doc.name);
    return super.uploadDocument(caseId, doc);
  }

  @override
  Future<void> startAnalysis(String caseId) async {}
}
