import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/consents/presentation/consent_routes.dart';
import 'package:dental_consent/features/customize/domain/customization_models.dart';
import 'package:dental_consent/features/customize/presentation/customize_routes.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';

/// The customisation screens (docs/dental-consent-api.md §10) on the fake server: adding an additions block and
/// saving back to the preview, the locked refusal, the removal that needs a reason, the conflict reload, a refused
/// change shown on its block, reset, the diff view and the tablet layout. Synthetic data.
void main() {
  // Seeds: cs-1 root canal (p1.s1 addition only, p1.s2 editable, p1.s5 locked and mandatory), cs-4 deep cleaning
  // (p1.s2 deletion restricted and not mandatory with [restrictedComposer]).
  FakeConsentRepository seeded() => FakeConsentRepository(
    patient: (id) async => Patient(id: id, fullName: 'مريض تجريبي'),
    scope: testConsentScope,
    latencyMs: 0,
    composer: restrictedComposer,
  );

  Finder editorScroll() => find.descendant(of: find.byKey(const Key('custom-editor-list')), matching: find.byType(Scrollable)).first;

  Future<void> openEditor(WidgetTester tester, FakeConsentRepository repo, String id, {Size size = phoneSize}) async {
    await pumpFeature(tester, location: ConsentRoutes.preview(id), consents: repo, size: size);
    await pumpUntil(tester, find.byKey(const Key('consent-header')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('consent-customize')));
    await pumpUntil(tester, find.byKey(const Key('custom-editor-list')));
  }

  Future<void> scrollTo(WidgetTester tester, Finder target) async {
    await tester.scrollUntilVisible(target, 250, scrollable: editorScroll());
    await tester.pump();
  }

  Future<void> fillSheet(WidgetTester tester, {String? ar, String? en, String? reason}) async {
    await pumpUntil(tester, find.byKey(const Key('custom-sheet')));
    if (ar != null) await tester.enterText(find.byKey(const Key('custom-field-ar')), ar);
    if (en != null) await tester.enterText(find.byKey(const Key('custom-field-en')), en);
    if (reason != null) await tester.enterText(find.byKey(const Key('custom-reason')), reason);
    await tester.ensureVisible(find.byKey(const Key('custom-sheet-save')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('custom-sheet-save')));
    await tester.pumpAndSettle();
  }

  testWidgets('mode A: an additions block after a block, then «حفظ النسخة المخصصة» saves revision 2 and the preview shows it', (tester) async {
    final repo = seeded();
    await openEditor(tester, repo, 'cs-1');
    expect(find.byKey(const Key('custom-base-revision')), findsOneWidget);
    expect(find.text('تعدّل على النسخة 1'), findsOneWidget);
    // Policy badges on the blocks.
    expect(find.descendant(of: find.byKey(const Key('custom-block-p1.s1')), matching: find.byKey(const Key('consent-policy-additionOnly'))), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('custom-block-p1.s1')), matching: find.byKey(const Key('consent-mandatory'))), findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(find.byKey(const Key('custom-save'))).onPressed, isNull);

    await scrollTo(tester, find.byKey(const Key('custom-add-after-p1.s2')));
    await tester.tap(find.byKey(const Key('custom-add-after-p1.s2')));
    await tester.pumpAndSettle();
    // One language at least: an empty sheet is refused.
    await fillSheet(tester);
    expect(find.text('اكتب النص.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('custom-field-ar')), 'تجنّب المضغ على السن المعالج حتى تركيب التاج.');
    await tester.enterText(find.byKey(const Key('custom-field-en')), 'Avoid chewing on the treated tooth until the crown is fitted.');
    await tester.ensureVisible(find.byKey(const Key('custom-sheet-save')));
    await tester.tap(find.byKey(const Key('custom-sheet-save')));
    await tester.pumpAndSettle();

    await scrollTo(tester, find.byKey(const Key('custom-block-x1')));
    expect(find.byKey(const Key('custom-status-added-x1')), findsOneWidget);
    expect(find.text('تغيير واحد غير محفوظ'), findsOneWidget);

    await tester.tap(find.byKey(const Key('custom-save')));
    await pumpUntil(tester, find.byKey(const Key('custom-preview-revision')));
    await tester.pumpAndSettle();
    expect(find.text('نسخة مخصصة لهذا المريض: النسخة 2'), findsOneWidget);
    expect(find.byKey(const Key('custom-editor-list')), findsNothing);
    final saved = await repo.revisions('cs-1');
    expect(saved.last.revisionNo, 2);
    expect((await repo.preview('cs-1')).blocks.map((b) => b.key), contains('x1'));
    await tester.scrollUntilVisible(find.byKey(const Key('consent-block-x1')), 300, scrollable: find.byType(Scrollable).first);
    expect(find.text('نص إضافي من الطبيب'), findsWidgets);
  });

  testWidgets('a locked block explains itself and refuses edits; mode B offers no removal of a mandatory block', (tester) async {
    await openEditor(tester, seeded(), 'cs-1');
    await scrollTo(tester, find.byKey(const Key('custom-block-p1.s5')));
    expect(find.byKey(const Key('custom-locked-p1.s5')), findsOneWidget);
    expect(find.descendant(of: find.byKey(const Key('custom-block-p1.s5')), matching: find.byKey(const Key('consent-policy-locked'))), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('custom-append-p1.s5')));
    await tester.tap(find.byKey(const Key('custom-append-p1.s5')));
    await tester.pump();
    expect(find.byKey(const Key('custom-refusal')), findsOneWidget);
    expect(find.text('قسم مقفل: نصه معتمد ولا يُعدَّل لأي مريض. يمكنك إضافة فقرة إضافية بعده.'), findsWidgets);
    expect(find.byKey(const Key('custom-sheet')), findsNothing);

    await tester.tap(find.byKey(const Key('custom-mode-b')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('custom-replace-p1.s5')));
    await tester.tap(find.byKey(const Key('custom-replace-p1.s5')));
    await tester.pump();
    expect(find.byKey(const Key('custom-sheet')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('custom-remove-p1.s5')));
    await tester.tap(find.byKey(const Key('custom-remove-p1.s5')));
    await tester.pump();
    expect(find.byKey(const Key('custom-remove-dialog')), findsNothing);
    expect(find.text('قسم إلزامي لا يمكن حذفه.'), findsOneWidget);
    expect(find.text('لا تغييرات بعد'), findsOneWidget);
  });

  testWidgets('removing a deletion-restricted block needs a reason; the reason reaches the change log', (tester) async {
    final repo = seeded();
    await openEditor(tester, repo, 'cs-4');
    await tester.tap(find.byKey(const Key('custom-mode-b')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('custom-remove-p1.s2')));
    expect(find.byKey(const Key('custom-policy-note-p1.s2')), findsOneWidget);
    await tester.tap(find.byKey(const Key('custom-remove-p1.s2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('custom-remove-dialog')), findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(find.byKey(const Key('custom-remove-confirm'))).onPressed, isNull);
    await tester.enterText(find.byKey(const Key('custom-remove-reason')), 'لا ينطبق على حالة المريض');
    await tester.pump();
    await tester.tap(find.byKey(const Key('custom-remove-confirm')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('custom-status-removed-p1.s2')), findsOneWidget);
    expect(find.text('سيُحذف هذا القسم عند الحفظ. السبب: لا ينطبق على حالة المريض'), findsOneWidget);

    // Restore, then remove again and save.
    await tester.tap(find.byKey(const Key('custom-undo-p1.s2')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('custom-status-removed-p1.s2')), findsNothing);
    await tester.ensureVisible(find.byKey(const Key('custom-remove-p1.s2')));
    await tester.tap(find.byKey(const Key('custom-remove-p1.s2')));
    await tester.pumpAndSettle();
    await tester.enterText(find.byKey(const Key('custom-remove-reason')), 'لا ينطبق على حالة المريض');
    await tester.pump();
    await tester.tap(find.byKey(const Key('custom-remove-confirm')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('custom-save')));
    await pumpUntil(tester, find.byKey(const Key('custom-preview-revision')));
    final diff = await repo.diff('cs-4');
    // One change row per language of the removed block, each with the reason.
    expect(diff.changes.map((c) => (c.op, c.key, c.reason)).toSet(), {('removed', 'p1.s2', 'لا ينطبق على حالة المريض')});
  });

  testWidgets('revision_conflict: the dialog reloads the newer revision, the unsaved change stays and saves on it', (tester) async {
    final repo = seeded();
    await openEditor(tester, repo, 'cs-1');
    await scrollTo(tester, find.byKey(const Key('custom-append-p1.s4')));
    await tester.tap(find.byKey(const Key('custom-append-p1.s4')));
    await tester.pumpAndSettle();
    await fillSheet(tester, ar: 'بديل إضافي ناقشه الطبيب مع المريض.');

    // Someone else saves revision 2 meanwhile.
    await tester.runAsync(
      () => repo.save(
        'cs-1',
        baseRevisionNo: 1,
        changes: const [AppendChange(key: 'p1.s1', lang: BlockLanguage.en, text: 'Note from another device.')],
      ),
    );
    await tester.tap(find.byKey(const Key('custom-save')));
    await pumpUntil(tester, find.byKey(const Key('custom-conflict-dialog')));
    expect(find.textContaining('(2)'), findsOneWidget);
    await tester.tap(find.byKey(const Key('custom-conflict-reload')));
    await pumpUntil(tester, find.text('تعدّل على النسخة 2'));
    expect(find.text('تغيير واحد غير محفوظ'), findsOneWidget);

    await tester.tap(find.byKey(const Key('custom-save')));
    await pumpUntil(tester, find.byKey(const Key('custom-preview-revision')));
    expect(find.text('نسخة مخصصة لهذا المريض: النسخة 3'), findsOneWidget);
  });

  testWidgets('a change the server refuses is shown on its block, with the Arabic message', (tester) async {
    final repo = _Refusing(seeded());
    await pumpFeature(tester, location: ConsentRoutes.preview('cs-1'), consents: repo);
    await pumpUntil(tester, find.byKey(const Key('consent-header')));
    await tester.tap(find.byKey(const Key('consent-customize')));
    await pumpUntil(tester, find.byKey(const Key('custom-editor-list')));
    await tester.tap(find.byKey(const Key('custom-mode-b')));
    await tester.pumpAndSettle();
    await scrollTo(tester, find.byKey(const Key('custom-replace-p1.s2')));
    await tester.tap(find.byKey(const Key('custom-replace-p1.s2')));
    await tester.pumpAndSettle();
    await fillSheet(tester, ar: 'فوائد معدلة للمريض.');
    await tester.tap(find.byKey(const Key('custom-save')));
    await pumpUntil(tester, find.byKey(const Key('custom-error-p1.s2-0')));
    expect(find.text('رُفض: القسم مقفل ولا يقبل أي تغيير.'), findsOneWidget);
    expect(find.text('رُفضت بعض التغييرات. راجع الأقسام المعلّمة بالأحمر.'), findsOneWidget);
    expect(find.byKey(const Key('custom-editor-list')), findsOneWidget);
  });

  testWidgets('reset to original asks first, then makes a new revision equal to the template', (tester) async {
    final repo = seeded();
    await repo.save(
      'cs-1',
      baseRevisionNo: 1,
      changes: const [ReplaceChange(key: 'p1.s2', lang: BlockLanguage.ar, text: 'فوائد معدلة.')],
    );
    await openEditor(tester, repo, 'cs-1');
    expect(find.text('تعدّل على النسخة 2'), findsOneWidget);
    await tester.tap(find.byKey(const Key('custom-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('custom-menu-reset')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('custom-reset-dialog')), findsOneWidget);
    await tester.tap(find.text('إلغاء'));
    await tester.pumpAndSettle();
    expect((await repo.revisions('cs-1')).length, 2);

    await tester.tap(find.byKey(const Key('custom-menu')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('custom-menu-reset')));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('custom-reset-confirm')));
    await pumpUntil(tester, find.text('تعدّل على النسخة 3'));
    expect(find.text('أُعيد النص إلى الأصل في النسخة 3.'), findsOneWidget);
    expect((await repo.revisions('cs-1')).last.mode, CustomizationMode.savedVersion);
    expect((await repo.diff('cs-1')).blocks, isEmpty);

    // The revisions list: three, the last current.
    await tester.tap(find.byKey(const Key('custom-open-revisions')));
    await pumpUntil(tester, find.byKey(const Key('custom-revision-3')));
    expect(find.descendant(of: find.byKey(const Key('custom-revision-3')), matching: find.byKey(const Key('custom-revision-current'))), findsOneWidget);
    expect(find.byKey(const Key('custom-revision-1')), findsOneWidget);
  });

  testWidgets('the diff view: insertions green and underlined, deletions red and struck through, per language; the change log with reasons', (tester) async {
    final repo = seeded();
    await repo.save(
      'cs-1',
      baseRevisionNo: 1,
      changes: const [ReplaceChange(key: 'p1.s2', lang: BlockLanguage.en, text: 'Relieves pain and keeps the natural tooth.', reason: 'صياغة أبسط للمريض')],
    );
    await pumpFeature(tester, location: CustomizeRoutes.compare('cs-1'), consents: repo);
    await pumpUntil(tester, find.byKey(const Key('custom-diff')));
    // Arabic first: nothing changed in Arabic.
    expect(find.byKey(const Key('custom-diff-empty')), findsOneWidget);
    await tester.tap(find.byKey(const Key('custom-diff-en')));
    await tester.pumpAndSettle();
    final card = find.byKey(const Key('custom-diff-p1.s2-en'));
    expect(card, findsOneWidget);
    final spans = <TextSpan>[];
    for (final rich in tester.widgetList<RichText>(find.descendant(of: card, matching: find.byType(RichText)))) {
      rich.text.visitChildren((s) {
        if (s is TextSpan && s.text != null) spans.add(s);
        return true;
      });
    }
    final inserted = spans.where((s) => s.style?.decoration == TextDecoration.underline);
    final deleted = spans.where((s) => s.style?.decoration == TextDecoration.lineThrough);
    expect(inserted, isNotEmpty);
    expect(deleted, isNotEmpty);
    expect(inserted.map((s) => s.text).join(), contains('keeps the natural tooth.'));
    expect(inserted.first.style!.color, isNot(deleted.first.style!.color));

    await tester.tap(find.byKey(const Key('custom-tab-changes')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('custom-change-reason-0')), findsOneWidget);
    expect(find.textContaining('صياغة أبسط للمريض', findRichText: true), findsOneWidget);
  });

  testWidgets('tablet: the editor and a live preview side by side; an unsaved block shows in the preview at once', (tester) async {
    await openEditor(tester, seeded(), 'cs-1', size: const Size(1180, 820));
    expect(find.byKey(const Key('custom-wide')), findsOneWidget);
    final live = find.byKey(const Key('custom-live-preview'));
    expect(live, findsOneWidget);
    expect(tester.getCenter(live).dx, lessThan(tester.getCenter(find.byKey(const Key('custom-editor-list'))).dx), reason: 'RTL: preview on the left');

    await scrollTo(tester, find.byKey(const Key('custom-add-after-p1.s1')));
    await tester.tap(find.byKey(const Key('custom-add-after-p1.s1')));
    await tester.pumpAndSettle();
    await fillSheet(tester, ar: 'ملاحظة خاصة.', en: 'A specific note.');
    final block = find.descendant(of: live, matching: find.byKey(const Key('consent-block-x1')));
    await tester.scrollUntilVisible(
      block,
      300,
      scrollable: find.descendant(of: live, matching: find.byType(Scrollable)).first,
    );
    expect(block, findsOneWidget);
  });

  testWidgets('the toolbar writes the template markup and the counter follows the limit', (tester) async {
    await openEditor(tester, seeded(), 'cs-1');
    await scrollTo(tester, find.byKey(const Key('custom-add-after-p1.s2')));
    await tester.tap(find.byKey(const Key('custom-add-after-p1.s2')));
    await tester.pumpAndSettle();
    final field = find.byKey(const Key('custom-field-en'));
    await tester.enterText(field, 'Rest today');
    await tester.tap(find.byKey(const Key('custom-bullet-en')));
    await tester.pump();
    expect(tester.widget<TextField>(field).controller!.text, '- Rest today');
    final c = tester.widget<TextField>(field).controller!;
    c.selection = const TextSelection(baseOffset: 2, extentOffset: 6);
    await tester.tap(find.byKey(const Key('custom-bold-en')));
    await tester.pump();
    expect(c.text, '- **Rest** today');
    expect(find.text('16 / 4000'), findsOneWidget);
    await tester.enterText(field, 'x' * 4001);
    await tester.pump();
    expect(find.text('4001 / 4000'), findsOneWidget);
  });
}

/// Refuses every save as the server does for a change against a locked block.
class _Refusing extends FakeConsentRepository {
  _Refusing(FakeConsentRepository base) : super(patient: base.patient, scope: base.scope, latencyMs: 0, composer: base.composer);

  @override
  Future<CustomizationResult> save(
    String consentId, {
    required int baseRevisionNo,
    CustomizationMode mode = CustomizationMode.savedVersion,
    required List<ContentChange> changes,
  }) async => throw const ApiError(
    'block_locked',
    'تعذّر تطبيق بعض التغييرات.',
    status: 422,
    details: {
      'changes': [
        {'index': 0, 'code': 'block_locked'},
      ],
    },
  );
}
