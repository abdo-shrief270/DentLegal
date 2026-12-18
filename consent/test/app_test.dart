import 'package:dental_consent/main.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

void main() {
  testWidgets('opens in Arabic, right to left, with the localised name, and switches to English', (tester) async {
    await tester.pumpWidget(const DentalConsentApp());
    await tester.pumpAndSettle();

    expect(find.text('Dental Consent'), findsOneWidget);
    expect(find.text('إقرارات الموافقة المستنيرة لعيادات الأسنان'), findsOneWidget);
    expect(Directionality.of(tester.element(find.byType(HomePlaceholder))), TextDirection.rtl);

    await tester.tap(find.text('English'));
    await tester.pumpAndSettle();

    expect(find.text('Informed-consent documents for dental clinics'), findsOneWidget);
    expect(Directionality.of(tester.element(find.byType(HomePlaceholder))), TextDirection.ltr);
  });
}
