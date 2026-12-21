import 'package:dental_consent/features/library/data/fake_library_repository.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/wizard/domain/wizard_state.dart';
import 'package:dental_consent/features/wizard/presentation/widgets/tooth_chart.dart';
import 'package:dental_consent/features/wizard/presentation/widgets/tooth_glyph.dart';
import 'package:dental_consent/features/wizard/presentation/wizard_controller.dart';
import 'package:dental_consent/features/wizard/presentation/wizard_routes.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';

/// The tooth chart in the procedures step: marking teeth of both dentitions, the FDI order written back, the
/// preselection from the typed numbers, and a chart that keeps the patient's right on the left in Arabic too.
void main() {
  const rctId = 'pr-ENDO-RCT';
  const field = Key('wizard-tooth-$rctId');
  const chartButton = Key('wizard-tooth-chart-$rctId');
  const patient = Patient(id: 'p-904', fullName: 'مريض تجريبي', nationalIdLast4: '0000', fileNo: 'F00001');

  group('FDI helpers', () {
    test('sorted: by quadrant 1 to 8, then from the midline', () {
      expect(ToothNumbers.sorted([55, 21, 18, 85, 11, 31, 48, 61, 11]), [11, 18, 21, 31, 48, 55, 61, 85]);
      expect(ToothNumbers.format([21, 12, 11]), '11, 12, 21');
      expect(ToothNumbers.format(const []), '');
    });

    test('parse keeps only valid numbers, Arabic-Indic accepted', () {
      expect(ToothNumbers.parse('٣٦، 99, 11 x 5'), {36, 11});
      expect(ToothNumbers.parse(''), isEmpty);
    });

    test('every tooth of both dentitions fits the tooth blank', () {
      final all = [for (var q = 1; q <= 8; q++) ...ToothChart.row(q)];
      expect(all, hasLength(52));
      final value = ToothNumbers.format(all);
      expect(value.length, lessThanOrEqualTo(WizardState.maxToothLength));
      expect(ToothNumbers.normalise(value), value);
    });

    test('rows run from the patient\'s right to left', () {
      expect(ToothChart.row(1), [18, 17, 16, 15, 14, 13, 12, 11]);
      expect(ToothChart.row(2), [21, 22, 23, 24, 25, 26, 27, 28]);
      expect(ToothChart.row(8), [85, 84, 83, 82, 81]);
      expect(ToothChart.row(7), [71, 72, 73, 74, 75]);
    });
  });

  /// The wizard on the procedures step with the root canal chosen.
  Future<ProviderContainer> openProcedures(WidgetTester tester, {Locale locale = const Locale('ar'), Size size = phoneSize}) async {
    final rct = (await const FakeLibraryRepository(latencyMs: 0).procedures('sp-endodontics')).firstWhere((p) => p.id == rctId);
    await pumpFeature(tester, location: WizardRoutes.start, locale: locale, size: size);
    await pumpUntil(tester, find.byKey(const Key('wizard-next')));
    final container = ProviderScope.containerOf(tester.element(find.byKey(const Key('wizard-next'))));
    final wizard = container.read(newConsentWizardProvider.notifier)..selectPatient(patient);
    expect(wizard.next(), isTrue);
    expect(wizard.next(), isTrue);
    wizard.toggleProcedure(rct);
    await pumpUntil(tester, find.byKey(field));
    return container;
  }

  Future<void> openChart(WidgetTester tester) async {
    await tester.ensureVisible(find.byKey(chartButton));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(chartButton));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tooth-chart-sheet')), findsOneWidget);
  }

  Future<void> tapTooth(WidgetTester tester, int n) async {
    await tester.tap(find.byKey(Key('tooth-$n')));
    await tester.pump();
  }

  String toothText(WidgetTester tester) => tester.widget<TextField>(find.byKey(field)).controller!.text;
  String stateTooth(ProviderContainer c) => c.read(newConsentWizardProvider).procedures.single.tooth;
  String summary(WidgetTester tester) => tester.widget<Text>(find.byKey(const Key('tooth-chart-summary'))).data!;

  testWidgets('teeth of both dentitions marked; Done writes them in FDI order to the field and the state', (tester) async {
    final c = await openProcedures(tester);
    await openChart(tester);
    for (final n in [21, 18, 11]) {
      await tapTooth(tester, n);
    }
    await tester.tap(find.byKey(const Key('tooth-chart-primary')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tooth-18')), findsNothing);
    await tapTooth(tester, 55);
    await tapTooth(tester, 85);
    await tapTooth(tester, 85); // marked, then unmarked
    expect(summary(tester), 'المحدد (4): 11, 18, 21, 55');

    await tester.tap(find.byKey(const Key('tooth-chart-done')));
    await tester.pumpAndSettle();
    expect(find.byKey(const Key('tooth-chart-sheet')), findsNothing);
    expect(toothText(tester), '11, 18, 21, 55');
    expect(stateTooth(c), '11, 18, 21, 55');
    expect(c.read(newConsentWizardProvider).procedures.single.placeholders.tooth, '11, 18, 21, 55');
  });

  testWidgets('tapping a quadrant\'s name marks all its teeth, and tapping it again clears them', (tester) async {
    final c = await openProcedures(tester);
    await openChart(tester);
    await tapTooth(tester, 12);
    await tester.tap(find.text('العلوي الأيمن'));
    await tester.pumpAndSettle();
    expect(summary(tester), 'المحدد (8): 11, 12, 13, 14, 15, 16, 17, 18');
    await tester.tap(find.text('العلوي الأيمن'));
    await tester.pumpAndSettle();
    await tester.tap(find.text('السفلي الأيسر'));
    await tester.pumpAndSettle();
    await tester.tap(find.byKey(const Key('tooth-chart-done')));
    await tester.pumpAndSettle();
    expect(stateTooth(c), '31, 32, 33, 34, 35, 36, 37, 38');
  });

  test('each tooth is drawn with the outline of its kind', () {
    expect([11, 22, 13, 14, 25, 16, 38, 51, 53, 54, 85].map(ToothKind.of).toList(), [
      ToothKind.incisor, ToothKind.incisor, ToothKind.canine, ToothKind.premolar, ToothKind.premolar, ToothKind.molar, ToothKind.molar, //
      ToothKind.incisor, ToothKind.canine, ToothKind.molar, ToothKind.molar,
    ]);
    for (final kind in ToothKind.values) {
      final p = ToothGlyph.outlines[kind]!;
      expect((p.length - 2) % 6, 0, reason: '$kind: a start point and whole cubic segments');
      expect([p[p.length - 2], p.last], [p[0], p[1]], reason: '$kind closes where it starts');
      final upper = ToothGlyph.outline(kind, const Size(24, 36), upper: true).getBounds();
      final lower = ToothGlyph.outline(kind, const Size(24, 36), upper: false).getBounds();
      expect(lower.top, closeTo(36 - upper.bottom, 0.01), reason: 'the lower tooth is the upper one flipped');
    }
  });

  testWidgets('the chart opens with the typed numbers marked; Clear and a dismissed sheet', (tester) async {
    final c = await openProcedures(tester);
    await tester.enterText(find.descendant(of: find.byKey(field), matching: find.byType(EditableText)), '٣٦ 37, 99');
    await tester.pump();
    await openChart(tester);
    expect(summary(tester), 'المحدد (2): 36, 37');
    await tapTooth(tester, 36);
    await tester.tap(find.byKey(const Key('tooth-chart-done')));
    await tester.pumpAndSettle();
    expect(toothText(tester), '37');
    expect(stateTooth(c), '37');

    // Dismissed: the field stays as it was.
    await openChart(tester);
    await tapTooth(tester, 11);
    await tester.tapAt(const Offset(10, 10));
    await tester.pumpAndSettle();
    expect(toothText(tester), '37');

    // Clear, then Done: the field is emptied.
    await openChart(tester);
    await tester.tap(find.byKey(const Key('tooth-chart-clear')));
    await tester.pump();
    expect(summary(tester), 'لم تُحدَّد أسنان بعد.');
    await tester.tap(find.byKey(const Key('tooth-chart-done')));
    await tester.pumpAndSettle();
    expect(toothText(tester), '');
    expect(stateTooth(c), '');
  });

  testWidgets('in Arabic the chart keeps the patient\'s right on the left of the screen', (tester) async {
    await openProcedures(tester);
    await openChart(tester);
    Offset at(int n) => tester.getCenter(find.byKey(Key('tooth-$n')));
    expect(at(18).dx, lessThan(at(11).dx));
    expect(at(11).dx, lessThan(at(21).dx));
    expect(at(18).dx, lessThan(at(28).dx));
    expect(at(48).dx, lessThan(at(38).dx));
    expect(at(18).dy, lessThan(at(48).dy));
    expect((at(18).dx - at(48).dx).abs(), lessThan(0.5));
    expect(tester.getCenter(find.text('R').first).dx, lessThan(tester.getCenter(find.text('L').first).dx));
    await tester.tap(find.byKey(const Key('tooth-chart-primary')));
    await tester.pumpAndSettle();
    expect(at(55).dx, lessThan(at(65).dx));
    expect(at(85).dx, lessThan(at(75).dx));
  });

  testWidgets('fits a 320 px phone without overflow, in both dentitions', (tester) async {
    await openProcedures(tester, size: const Size(320, 640), locale: const Locale('en'));
    await openChart(tester);
    for (final n in [18, 28, 48, 38]) {
      final r = tester.getRect(find.byKey(Key('tooth-$n')));
      expect(r.left, greaterThanOrEqualTo(0));
      expect(r.right, lessThanOrEqualTo(320));
    }
    await tester.tap(find.byKey(const Key('tooth-chart-primary')));
    await tester.pumpAndSettle();
    await tapTooth(tester, 65);
    expect(tester.takeException(), isNull);
    await tester.tap(find.byKey(const Key('tooth-chart-done')));
    await tester.pumpAndSettle();
    expect(toothText(tester), '65');
    expect(tester.takeException(), isNull);
  });
}
