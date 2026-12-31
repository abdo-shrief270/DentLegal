import 'package:dental_consent/features/library/domain/template_body.dart';
import 'package:dental_consent/features/library/presentation/widgets/template_body_view.dart';
import 'package:dental_consent/l10n/app_localizations.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The section body syntax: paragraphs, `- ` bullets, `**bold**` and `{{placeholders}}` as chips.
void main() {
  group('parse', () {
    test('paragraphs split on blank lines; lines inside one are joined', () {
      final blocks = parseTemplateBody('First line\nsame paragraph.\n\nSecond paragraph.');
      expect(blocks, hasLength(2));
      expect((blocks[0] as BodyParagraph).inlines, [const BodyText('First line same paragraph.')]);
      expect((blocks[1] as BodyParagraph).inlines, [const BodyText('Second paragraph.')]);
    });

    test('a run of "- " lines is one bullet list, between paragraphs', () {
      final blocks = parseTemplateBody('Risks:\n- Pain.\n- Swelling.\nAfter the list.');
      expect(blocks.map((b) => b.runtimeType), [BodyParagraph, BodyBullets, BodyParagraph]);
      expect((blocks[1] as BodyBullets).items, [
        [const BodyText('Pain.')],
        [const BodyText('Swelling.')],
      ]);
    });

    test('bold runs and placeholders, also a placeholder inside bold', () {
      expect(parseInlines('Tooth {{tooth}} is **weak** now.'), [
        const BodyText('Tooth '),
        const BodyPlaceholder('tooth'),
        const BodyText(' is '),
        const BodyText('weak', bold: true),
        const BodyText(' now.'),
      ]);
      expect(parseInlines('**Area {{ area }}**'), [const BodyText('Area ', bold: true), const BodyPlaceholder('area')]);
    });

    test('anything else stays plain text: unclosed bold, odd braces, markup', () {
      expect(parseInlines('a ** b'), [const BodyText('a ** b')]);
      expect(parseInlines('{{ not valid! }} <b>x</b>'), [const BodyText('{{ not valid! }} <b>x</b>')]);
      expect(parseTemplateBody(''), isEmpty);
    });
  });

  group('render', () {
    Future<void> pump(WidgetTester tester, String source, String lang) => tester.pumpWidget(
      MaterialApp(
        locale: const Locale('en'),
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        supportedLocales: AppLocalizations.supportedLocales,
        home: Scaffold(
          body: TemplateBodyView(source: source, languageCode: lang),
        ),
      ),
    );

    testWidgets('bullets, bold and placeholder chips labelled in the text\'s own language', (tester) async {
      await pump(tester, 'Treat tooth {{tooth}} in the {{area}} area.\n\n- **Pain** may happen.\n- Swelling.', 'en');
      expect(find.byType(PlaceholderChip), findsNWidgets(2));
      expect(find.text('Tooth no.'), findsOneWidget);
      expect(find.text('Area'), findsOneWidget);
      expect(find.text('•'), findsNWidgets(2));
      final rich = tester.widgetList<RichText>(find.byType(RichText)).map((r) => r.text.toPlainText()).join('|');
      expect(rich, contains('Pain may happen.'));
      final spans = <TextSpan>[];
      for (final r in tester.widgetList<RichText>(find.byType(RichText))) {
        r.text.visitChildren((span) {
          if (span is TextSpan) spans.add(span);
          return true;
        });
      }
      final bold = spans.firstWhere((s) => s.text == 'Pain');
      expect(bold.style?.fontWeight, FontWeight.w800);
      expect(Directionality.of(tester.element(find.text('•').first)), TextDirection.ltr);
    });

    testWidgets('Arabic text is right to left with Arabic chip labels, whatever the app language', (tester) async {
      await pump(tester, 'خلع السن {{tooth}}.', 'ar');
      expect(find.text('رقم السن'), findsOneWidget);
      expect(Directionality.of(tester.element(find.byType(PlaceholderChip))), TextDirection.rtl);
    });
  });
}
