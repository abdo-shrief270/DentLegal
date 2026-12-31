import 'package:dental_consent/core/theme/consent_theme.dart';
import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/consents/presentation/consent_routes.dart';
import 'package:dental_consent/features/customize/domain/change_rules.dart';
import 'package:dental_consent/features/customize/domain/customization_models.dart';
import 'package:dental_consent/features/customize/presentation/customize_providers.dart';
import 'package:dental_consent/features/customize/presentation/widgets/diff_text.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';

/// Customisation follow-ups: the doctor chooses the mode a revision is saved in (§10: `additional_text`, `advanced`,
/// `saved_version`), and the diff shows the template markup rendered (bold, bullets) with the insert and delete
/// highlighting. Synthetic data.
void main() {
  group('save mode', () {
    test('mode A only while every change is an addition; a choice it no longer allows is sent as advanced', () {
      const add = AddBlockChange(afterKey: 'p1.s2', bodyAr: 'نص', bodyEn: '');
      const append = AppendChange(key: 'p1.s1', lang: BlockLanguage.ar, text: 'نص');
      const replaceOwn = ReplaceChange(key: 'x1', lang: BlockLanguage.ar, text: 'نص');
      const replaceTemplate = ReplaceChange(key: 'p1.s2', lang: BlockLanguage.ar, text: 'نص');
      const removeTemplate = RemoveBlockChange(key: 'p1.s3', reason: 'سبب');
      expect(ChangeRules.additionsOnly(const [add, append, replaceOwn, RemoveBlockChange(key: 'x2')]), isTrue);
      expect(ChangeRules.additionsOnly(const [add, replaceTemplate]), isFalse);
      expect(ChangeRules.additionsOnly(const [removeTemplate]), isFalse);

      const state = CustomizeState(changes: [add], saveMode: CustomizationMode.additionalText);
      expect(state.effectiveSaveMode, CustomizationMode.additionalText);
      expect(const CustomizeState(changes: [add, replaceTemplate], saveMode: CustomizationMode.additionalText).effectiveSaveMode, CustomizationMode.advanced);
      expect(const CustomizeState().effectiveSaveMode, CustomizationMode.savedVersion, reason: 'the default, as before');
    });

    FakeConsentRepository seeded() => FakeConsentRepository(
      patient: (id) async => Patient(id: id, fullName: 'مريض تجريبي'),
      scope: testConsentScope,
      latencyMs: 0,
    );

    Finder editorScroll() => find.descendant(of: find.byKey(const Key('custom-editor-list')), matching: find.byType(Scrollable)).first;

    Future<void> openEditor(WidgetTester tester, FakeConsentRepository repo) async {
      await pumpFeature(tester, location: ConsentRoutes.preview('cs-1'), consents: repo);
      await pumpUntil(tester, find.byKey(const Key('consent-header')));
      await tester.pump();
      await tester.tap(find.byKey(const Key('consent-customize')));
      await pumpUntil(tester, find.byKey(const Key('custom-editor-list')));
    }

    Future<void> sheet(WidgetTester tester, {String? ar}) async {
      await pumpUntil(tester, find.byKey(const Key('custom-sheet')));
      if (ar != null) await tester.enterText(find.byKey(const Key('custom-field-ar')), ar);
      await tester.ensureVisible(find.byKey(const Key('custom-sheet-save')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custom-sheet-save')));
      await tester.pumpAndSettle();
    }

    testWidgets('the doctor saves an addition as «نص إضافي» (mode A)', (tester) async {
      final repo = seeded();
      await openEditor(tester, repo);
      expect(find.byKey(const Key('custom-save-mode')), findsNothing, reason: 'nothing to save yet');
      await tester.scrollUntilVisible(find.byKey(const Key('custom-add-after-p1.s2')), 250, scrollable: editorScroll());
      await tester.ensureVisible(find.byKey(const Key('custom-add-after-p1.s2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custom-add-after-p1.s2')));
      await tester.pumpAndSettle();
      await sheet(tester, ar: 'تجنّب المضغ على السن المعالج حتى تركيب التاج.');

      expect(find.byKey(const Key('custom-save-mode-saved_version')), findsOneWidget);
      await tester.tap(find.byKey(const Key('custom-save-mode')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('custom-save-mode-sheet')), findsOneWidget);
      expect(find.text('كيف تُحفظ هذه التعديلات؟'), findsOneWidget);
      expect(find.text('إضافات فقط: فقرات جديدة أو نص يُلحق بالفقرات، دون تغيير نص القالب.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('custom-save-mode-option-additional_text')));
      await tester.pumpAndSettle();
      expect(find.byKey(const Key('custom-save-mode-additional_text')), findsOneWidget);

      await tester.tap(find.byKey(const Key('custom-save')));
      await pumpUntil(tester, find.byKey(const Key('custom-preview-revision')));
      expect((await repo.revisions('cs-1')).last.mode, CustomizationMode.additionalText);
    });

    testWidgets('after rewriting template text, mode A is not offered; advanced is saved as advanced', (tester) async {
      final repo = seeded();
      await openEditor(tester, repo);
      await tester.tap(find.byKey(const Key('custom-mode-b')));
      await tester.pumpAndSettle();
      await tester.scrollUntilVisible(find.byKey(const Key('custom-replace-p1.s2')), 250, scrollable: editorScroll());
      await tester.ensureVisible(find.byKey(const Key('custom-replace-p1.s2')));
      await tester.pumpAndSettle();
      await tester.tap(find.byKey(const Key('custom-replace-p1.s2')));
      await tester.pumpAndSettle();
      await sheet(tester, ar: 'فوائد العلاج كما شرحها الطبيب للمريض.');

      await tester.tap(find.byKey(const Key('custom-save-mode')));
      await tester.pumpAndSettle();
      final a = tester.widget<RadioListTile<CustomizationMode>>(find.byKey(const Key('custom-save-mode-option-additional_text')));
      expect(a.enabled, isFalse);
      expect(find.text('غير متاح: تتضمن التعديلات إعادة صياغة لنص القالب أو حذفاً منه.'), findsOneWidget);
      await tester.tap(find.byKey(const Key('custom-save-mode-option-advanced')));
      await tester.pumpAndSettle();

      await tester.tap(find.byKey(const Key('custom-save')));
      await pumpUntil(tester, find.byKey(const Key('custom-preview-revision')));
      expect((await repo.revisions('cs-1')).last.mode, CustomizationMode.advanced);
    });
  });

  group('diff markup', () {
    test('bold and bullets are rendered from the old text for deletions and the new one for the rest', () {
      // "- **Rest** today" → "- **Rest** today and **avoid** hot drinks"; "- Ice" removed as a line.
      final runs = markupRuns(const [
        DiffOp(DiffOpKind.equal, '- **Rest** today'),
        DiffOp(DiffOpKind.insert, ' and **avoid** hot drinks'),
        DiffOp(DiffOpKind.equal, '\n'),
        DiffOp(DiffOpKind.delete, '- **Ice** packs'),
      ]);
      expect(runs, [
        (text: '• ', kind: DiffOpKind.equal, bold: false),
        (text: 'Rest', kind: DiffOpKind.equal, bold: true),
        (text: ' today', kind: DiffOpKind.equal, bold: false),
        (text: ' and ', kind: DiffOpKind.insert, bold: false),
        (text: 'avoid', kind: DiffOpKind.insert, bold: true),
        (text: ' hot drinks', kind: DiffOpKind.insert, bold: false),
        (text: '\n', kind: DiffOpKind.equal, bold: false),
        (text: '• ', kind: DiffOpKind.delete, bold: false),
        (text: 'Ice', kind: DiffOpKind.delete, bold: true),
        (text: ' packs', kind: DiffOpKind.delete, bold: false),
      ]);
    });

    test('a word made bold shows bold and inserted; an unclosed ** and a dash inside a line stay as typed', () {
      final made = markupRuns(const [DiffOp(DiffOpKind.delete, 'risk'), DiffOp(DiffOpKind.insert, '**risk**'), DiffOp(DiffOpKind.equal, ' of pain')]);
      expect(made, [
        (text: 'risk', kind: DiffOpKind.delete, bold: false),
        (text: 'risk', kind: DiffOpKind.insert, bold: true),
        (text: ' of pain', kind: DiffOpKind.equal, bold: false),
      ]);
      final plain = markupRuns(const [DiffOp(DiffOpKind.equal, 'a - b **c')]);
      expect(plain.single.text, 'a - b **c');
    });

    testWidgets('the diff widget shows no markup characters and keeps the highlighting', (tester) async {
      AppColors.use(Brightness.light);
      await tester.pumpWidget(
        MaterialApp(
          theme: buildConsentTheme(Brightness.light),
          home: const Scaffold(
            body: DiffText(lang: BlockLanguage.en, ops: [DiffOp(DiffOpKind.equal, '- **Rest** today'), DiffOp(DiffOpKind.insert, ' and **avoid** hot drinks')]),
          ),
        ),
      );
      final text = tester
          .widget<RichText>(find.descendant(of: find.byType(DiffText), matching: find.byType(RichText)))
          .text
          .toPlainText(includeSemanticsLabels: false);
      expect(text, '• Rest today and avoid hot drinks');
      final spans = <TextSpan>[];
      tester.widget<RichText>(find.descendant(of: find.byType(DiffText), matching: find.byType(RichText))).text.visitChildren((s) {
        if (s is TextSpan && s.text != null) spans.add(s);
        return true;
      });
      final avoid = spans.firstWhere((s) => s.text == 'avoid');
      expect(avoid.style?.decoration, TextDecoration.underline);
      expect(avoid.style?.fontWeight, FontWeight.w900);
      expect(spans.firstWhere((s) => s.text == 'Rest').style?.fontWeight, FontWeight.w800);
    });
  });
}
