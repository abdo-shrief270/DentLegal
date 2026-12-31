import 'package:dental_consent/core/theme/consent_theme.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/consents/presentation/widgets/consent_document_view.dart';
import 'package:dental_consent/l10n/app_localizations.dart';
import 'package:dl_core/theme/app_colors.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// The document view in patient mode (`arabicOnly`) shows the Arabic text alone; the clinic's view keeps both
/// languages. The document (and so its hash) is the same object in both.
void main() {
  const englishBody = 'Zebra sentence that only exists in English.';
  const englishTitle = 'Distinctive English Consent Title';
  const englishProcedure = 'Distinctive English Procedure';
  const englishField = 'Distinctive English Field';
  const englishOption = 'Distinctive English Option';
  const englishClinic = 'Distinctive English Clinic';

  ConsentDocument document(LanguageLayout layout) => ConsentDocument(
    consentId: 'c-1',
    number: 'DC-0001',
    layout: layout,
    watermark: 'draft',
    header: const DocumentHeader(
      clinicNameAr: 'عيادة الاختبار',
      clinicNameEn: englishClinic,
      doctorName: 'د. اختبار',
      patientName: 'مريض تجريبي',
      titleAr: 'إقرار تجريبي',
      titleEn: englishTitle,
      procedures: [
        HeaderProcedure(
          nameAr: 'إجراء تجريبي',
          nameEn: englishProcedure,
          fields: [
            HeaderField(
              key: 'side',
              type: 'choice',
              labelAr: 'الجهة',
              labelEn: englishField,
              options: [HeaderFieldOption(key: 'l', labelAr: 'يسار', labelEn: englishOption, checked: true)],
            ),
          ],
        ),
      ],
    ),
    blocks: const [
      ConsentBlock(key: 'p1.s1', procedureIndex: 1, sectionType: 'description', bodyAr: 'جملة عربية مميزة للاختبار.', bodyEn: englishBody),
      ConsentBlock(key: 'p1.s2', procedureIndex: 1, sectionType: 'patient_ack', bodyAr: 'أقر بأنني قرأت النص.', bodyEn: 'I acknowledge the zebra text.'),
    ],
  );

  Future<void> pump(WidgetTester tester, ConsentDocument doc, {required bool arabicOnly}) async {
    await tester.binding.setSurfaceSize(const Size(1024, 2400));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    AppColors.use(Brightness.light);
    await tester.pumpWidget(
      MaterialApp(
        theme: buildConsentTheme(Brightness.light),
        // The app in English: patient mode is Arabic all the same.
        locale: const Locale('en'),
        supportedLocales: AppLocalizations.supportedLocales,
        localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
        home: Scaffold(
          body: Stack(
            children: [
              ConsentDocumentView(document: doc, showEditBadges: !arabicOnly, arabicOnly: arabicOnly),
              Positioned.fill(child: DraftWatermark(arabicOnly: arabicOnly)),
            ],
          ),
        ),
      ),
    );
    await tester.pump();
  }

  Finder english(String text) => find.textContaining(text, findRichText: true);

  for (final layout in LanguageLayout.values) {
    testWidgets('patient mode (${layout.code}): Arabic only, no English text anywhere in the document', (tester) async {
      await pump(tester, document(layout), arabicOnly: true);
      expect(find.textContaining('جملة عربية مميزة', findRichText: true), findsOneWidget);
      expect(find.text('إقرار تجريبي'), findsOneWidget);
      expect(find.textContaining('إجراء تجريبي', findRichText: true), findsWidgets);
      expect(find.textContaining('الجهة', findRichText: true), findsOneWidget);
      expect(find.text('يسار'), findsOneWidget);
      for (final t in [englishBody, 'zebra text', englishTitle, englishProcedure, englishField, englishOption, englishClinic]) {
        expect(english(t), findsNothing, reason: '«$t» is English');
      }
      expect(find.byKey(const Key('consent-body-en')), findsNothing);
      expect(find.byKey(const Key('consent-side-by-side')), findsNothing);
      expect(find.byKey(const Key('consent-sequential')), findsNothing);
      expect(find.byKey(const Key('consent-body-ar')), findsNWidgets(2));
      expect(find.text('English'), findsNothing, reason: 'no language label or switch');
      expect(find.text('مسودة غير معتمدة'), findsOneWidget, reason: 'the watermark without «DRAFT»');
      // The document's headings and labels are Arabic too, though the app is in English.
      final ar = lookupAppLocalizations(const Locale('ar'));
      final en = lookupAppLocalizations(const Locale('en'));
      expect(find.text(ar.consentHeaderDoctor), findsOneWidget);
      expect(find.text(en.consentHeaderDoctor), findsNothing);
      expect(find.text(ar.consentGroupProcedure(1)), findsOneWidget);
      expect(find.text(en.consentGroupProcedure(1)), findsNothing);
    });

    testWidgets('clinic view (${layout.code}): both languages, unchanged', (tester) async {
      await pump(tester, document(layout), arabicOnly: false);
      expect(find.textContaining('جملة عربية مميزة', findRichText: true), findsOneWidget);
      for (final t in [englishBody, englishTitle, englishProcedure, englishField, englishOption, englishClinic]) {
        expect(english(t), findsWidgets, reason: '«$t» is shown to the clinic');
      }
      expect(find.byKey(const Key('consent-body-en')), findsNWidgets(2));
      expect(find.byKey(Key(layout == LanguageLayout.sideBySide ? 'consent-side-by-side' : 'consent-sequential')), findsNWidgets(2));
      expect(find.textContaining('DRAFT'), findsOneWidget);
      expect(find.text(lookupAppLocalizations(const Locale('en')).consentHeaderDoctor), findsOneWidget, reason: 'the app language');
    });
  }
}
