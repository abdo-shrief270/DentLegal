// Renders the app's main screens in each candidate brand palette ([BrandPalette.all]), light and dark, as PNGs for
// the colour-choice sheet. Not part of `flutter test` (it lives outside test/); run it on its own:
//
//   flutter test tool/palette_screens/palette_screens_test.dart --dart-define=SCREENSHOTS=true --dart-define=OUT=/some/dir
//
// The whole app on its fakes (synthetic patients only), a 390×844 phone at 2×, with the real fonts (Tajawal and the
// icon fonts, from the font manifest) instead of the test font, and real shadows. SCREENSHOTS=true hides the fake-data
// badges, as in the store captures.
import 'dart:convert';
import 'dart:io';
import 'dart:math' as math;
import 'dart:ui' as ui;

import 'package:dental_consent/app.dart';
import 'package:dental_consent/core/router/app_router.dart';
import 'package:dental_consent/core/theme/consent_theme.dart';
import 'package:dental_consent/features/auth/data/fake_auth_repository.dart';
import 'package:dental_consent/features/auth/presentation/auth_controller.dart';
import 'package:dental_consent/features/consents/presentation/consent_routes.dart';
import 'package:dental_consent/features/library/data/fake_library_repository.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/signing/presentation/signing_providers.dart';
import 'package:dental_consent/features/wizard/presentation/wizard_controller.dart';
import 'package:dental_consent/features/wizard/presentation/wizard_routes.dart';
import 'package:dl_core/security/app_lock.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/services.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

import '../../test/support/app_harness.dart';
import '../../test/support/signing_helpers.dart' show TestStaffVerifier;

const _out = String.fromEnvironment('OUT', defaultValue: 'build/palette_screens');
const _size = Size(390, 844);
const _dpr = 2.0;
final _shot = GlobalKey();

Future<void> _loadFonts() async {
  final manifest = jsonDecode(await rootBundle.loadString('FontManifest.json')) as List<dynamic>;
  for (final family in manifest.cast<Map<String, dynamic>>()) {
    final loader = FontLoader(family['family'] as String);
    for (final font in (family['fonts'] as List<dynamic>).cast<Map<String, dynamic>>()) {
      loader.addFont(rootBundle.load(font['asset'] as String));
    }
    await loader.load();
  }
}

Future<void> _capture(WidgetTester tester, String name) async {
  await tester.pump(const Duration(milliseconds: 400));
  await tester.pump(const Duration(milliseconds: 400));
  final boundary = _shot.currentContext!.findRenderObject()! as RenderRepaintBoundary;
  await tester.runAsync(() async {
    final image = await boundary.toImage(pixelRatio: _dpr);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    final file = File('$_out/$name.png')..createSync(recursive: true);
    await file.writeAsBytes(bytes!.buffer.asUint8List());
  });
}

/// A synthetic handwritten-looking signature (the store captures' loop), drawn across the pad.
Future<void> _sign(WidgetTester tester) async {
  final rect = tester.getRect(find.byKey(const Key('signature-pad')));
  Offset at(int i) {
    final t = i / 160 * 5.2 * math.pi;
    final y = 0.5 - 0.17 * math.cos(t) * (1 - 0.25 * i / 160) + 0.05 * math.sin(i / 160 * math.pi);
    final x = 0.1 + 0.034 * t - 0.05 * math.sin(t) + (0.5 - y) * 0.12;
    return rect.topLeft + Offset(rect.width * x, rect.height * (0.15 + 0.7 * y));
  }

  final gesture = await tester.startGesture(at(0), buttons: kPrimaryButton);
  for (var i = 1; i <= 160; i++) {
    await gesture.moveTo(at(i));
    await tester.pump(const Duration(milliseconds: 8));
  }
  await gesture.up();
  await tester.pump();
}

void main() {
  setUpAll(_loadFonts);
  // A test run, though outside test/.
  // ignore: invalid_use_of_visible_for_testing_member
  setUp(() => SharedPreferences.setMockInitialValues({}));
  tearDown(() => BrandColors.palette = BrandPalette.indigo);

  const rctId = 'pr-ENDO-RCT';
  const patient = Patient(id: 'p-904', fullName: 'سارة عبدالله التجريبية', nationalIdLast4: '4417', fileNo: 'F00904');

  for (final MapEntry(key: id, value: palette) in BrandPalette.all.entries) {
    for (final brightness in Brightness.values) {
      final mode = brightness.name;
      testWidgets('$id $mode', (tester) async {
        BrandColors.palette = palette;
        debugDisableShadows = false;
        addTearDown(() => debugDisableShadows = true);
        tester.platformDispatcher.platformBrightnessTestValue = brightness;
        addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
        await tester.binding.setSurfaceSize(_size);
        tester.view
          ..physicalSize = _size * _dpr
          ..devicePixelRatio = _dpr;
        addTearDown(tester.view.reset);
        addTearDown(() => tester.binding.setSurfaceSize(null));

        final c = makeContainer(extra: [staffVerifierProvider.overrideWithValue(TestStaffVerifier())]);
        await c.read(authControllerProvider.notifier).restore();
        await c.read(appLockProvider.notifier).init();
        await tester.pumpWidget(
          RepaintBoundary(
            key: _shot,
            child: UncontrolledProviderScope(container: c, child: const DentalConsentApp()),
          ),
        );
        await signIn(tester, FakeAuthRepository.demoEmail, FakeAuthRepository.demoPassword);
        await waitFor(tester, find.textContaining('مرحبًا'));
        await tester.pump(const Duration(seconds: 2));
        await _capture(tester, '${id}_${mode}_1_home');

        final router = c.read(appRouterProvider);

        // The wizard's procedures step with a root canal chosen, then its tooth chart.
        router.push(WizardRoutes.start);
        await waitFor(tester, find.byKey(const Key('wizard-next')));
        final rct = (await const FakeLibraryRepository(latencyMs: 0).procedures('sp-endodontics')).firstWhere((p) => p.id == rctId);
        final wizard = c.read(newConsentWizardProvider.notifier)..selectPatient(patient);
        wizard
          ..next()
          ..next()
          ..toggleProcedure(rct);
        await waitFor(tester, find.byKey(const Key('wizard-tooth-$rctId')));
        await tester.enterText(find.byKey(const Key('wizard-tooth-$rctId')), '36, 37');
        await tester.pump(const Duration(seconds: 1));
        await _capture(tester, '${id}_${mode}_2_procedures');
        final chart = find.byKey(const Key('wizard-tooth-chart-$rctId'));
        await tester.ensureVisible(chart);
        await tester.pumpAndSettle();
        await tester.tap(chart);
        await tester.pumpAndSettle();
        await tester.tap(find.byKey(const Key('tooth-46')));
        await tester.pump();
        await _capture(tester, '${id}_${mode}_3_tooth_chart');
        await tester.tap(find.byKey(const Key('tooth-chart-done')));
        await tester.pumpAndSettle();

        // A record.
        router.go(ConsentRoutes.detail('cs-4'));
        await waitFor(tester, find.byKey(const Key('consent-detail-preview')));
        await tester.pump(const Duration(seconds: 1));
        await _capture(tester, '${id}_${mode}_4_record');

        // Patient mode: the reading screen, then the signature pad with a signature drawn.
        router.go(ConsentRoutes.preview('cs-1'));
        await waitFor(tester, find.byKey(const Key('consent-present')));
        await tester.tap(find.byKey(const Key('consent-present')));
        await waitFor(tester, find.byKey(const Key('signatory-start')));
        await tester.pump(const Duration(milliseconds: 600));
        await tester.ensureVisible(find.byKey(const Key('signatory-start')));
        await tester.pump();
        await tester.tap(find.byKey(const Key('signatory-start')));
        await waitFor(tester, find.byKey(const Key('reading-continue')));
        await tester.drag(find.byKey(const Key('consent-document')), const Offset(0, -500));
        await tester.pump(const Duration(milliseconds: 500));
        await _capture(tester, '${id}_${mode}_5_reading');
        final cont = find.byKey(const Key('reading-continue'));
        for (var i = 0; i < 40 && tester.widget<ButtonStyleButton>(cont).onPressed == null; i++) {
          await tester.drag(find.byKey(const Key('consent-document')), const Offset(0, -1500));
          await tester.pump(const Duration(milliseconds: 100));
        }
        await tester.tap(cont);
        await waitFor(tester, find.byKey(const Key('signature-pad')));
        await tester.pump(const Duration(milliseconds: 600));
        await _sign(tester);
        await _capture(tester, '${id}_${mode}_6_signing');
      });
    }
  }
}
