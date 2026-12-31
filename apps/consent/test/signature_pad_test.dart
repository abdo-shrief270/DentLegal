import 'dart:typed_data';

import 'package:dental_consent/features/signing/data/fake_signing_repository.dart';
import 'package:dental_consent/features/signing/domain/ink.dart';
import 'package:dental_consent/features/signing/presentation/widgets/signature_pad.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import 'support/signing_helpers.dart';

/// The signature pad with simulated gestures: finger, stylus and mouse; one pointer at a time; no page scroll while
/// drawing; the device check; and the PNG export the server accepts.
void main() {
  Future<SignatureController> pumpPad(WidgetTester tester, {bool inScrollView = false, bool enabled = true}) async {
    await tester.binding.setSurfaceSize(const Size(390, 844));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    final controller = SignatureController();
    addTearDown(controller.dispose);
    final pad = Padding(
      padding: const EdgeInsets.all(20),
      child: SignaturePad(controller: controller, enabled: enabled, hint: 'وقّع هنا'),
    );
    await tester.pumpWidget(
      MaterialApp(
        home: Scaffold(
          body: inScrollView ? ListView(key: const Key('page'), children: [const SizedBox(height: 100), pad, const SizedBox(height: 1500)]) : pad,
        ),
      ),
    );
    return controller;
  }

  testWidgets('a finger draws one smooth stroke that passes the check; clear empties it', (tester) async {
    final c = await pumpPad(tester);
    expect(c.isEmpty, isTrue);
    expect(find.text('وقّع هنا'), findsOneWidget);
    await drawSignature(tester);
    expect(c.strokes, hasLength(1));
    expect(c.strokes.single.samples.length, greaterThan(20));
    expect(find.text('وقّع هنا'), findsNothing, reason: 'the hint goes once there is ink');
    for (final s in c.strokes.single.samples) {
      expect(s.width, inInclusiveRange(1.2, 2.6));
    }
    expect(c.check(), SignatureCheck.ok);
    c.clear();
    await tester.pump();
    expect(c.isEmpty, isTrue);
    expect(c.check(), SignatureCheck.blank);
  });

  testWidgets('stylus and mouse draw too; a mouse moving without a button does not', (tester) async {
    final c = await pumpPad(tester);
    await drawSignature(tester, kind: PointerDeviceKind.stylus);
    await drawSignature(tester, kind: PointerDeviceKind.mouse, pointer: 2, from: 0.2, span: 0.5);
    expect(c.strokes, hasLength(2));

    final hover = await tester.createGesture(kind: PointerDeviceKind.mouse, pointer: 3);
    await hover.addPointer(location: tester.getCenter(find.byKey(const Key('signature-pad'))));
    await hover.moveBy(const Offset(40, 10));
    await tester.pump();
    await hover.removePointer();
    expect(c.strokes, hasLength(2));
  });

  testWidgets('a second finger (or a palm) while drawing is ignored', (tester) async {
    final c = await pumpPad(tester);
    final rect = tester.getRect(find.byKey(const Key('signature-pad')));
    final first = await tester.startGesture(rect.center, pointer: 1);
    final palm = await tester.startGesture(rect.bottomRight - const Offset(20, 20), pointer: 2);
    for (var i = 0; i < 10; i++) {
      await first.moveBy(const Offset(12, 3));
      await palm.moveBy(const Offset(-5, -5));
      await tester.pump(const Duration(milliseconds: 8));
    }
    await palm.up();
    await first.up();
    await tester.pump();
    expect(c.strokes, hasLength(1));
    expect(c.strokes.single.samples.first.point.dx, closeTo(rect.width / 2, 1));
  });

  testWidgets('drawing inside a scrolling page draws and does not scroll the page', (tester) async {
    final c = await pumpPad(tester, inScrollView: true);
    final before = tester.getTopLeft(find.byKey(const Key('signature-pad')));
    final rect = tester.getRect(find.byKey(const Key('signature-pad')));
    final g = await tester.startGesture(rect.center + const Offset(-100, -40));
    for (var i = 0; i < 20; i++) {
      await g.moveBy(const Offset(10, 6));
      await tester.pump(const Duration(milliseconds: 8));
    }
    await g.up();
    await tester.pump();
    expect(tester.getTopLeft(find.byKey(const Key('signature-pad'))), before);
    expect(c.strokes, hasLength(1));
  });

  testWidgets('a short tick fails the device check', (tester) async {
    final c = await pumpPad(tester);
    await drawSignature(tester, from: 0.4, span: 0.1);
    expect(c.check(), isNot(SignatureCheck.ok));
  });

  testWidgets('disabled: shows the ink, takes no input', (tester) async {
    final c = await pumpPad(tester, enabled: false);
    await drawSignature(tester);
    expect(c.isEmpty, isTrue);
  });

  testWidgets('exports a PNG on white, 1,600 px wide, that the server check accepts; only the image leaves the pad', (tester) async {
    final c = await pumpPad(tester);
    await drawSignature(tester);
    final png = (await tester.runAsync(c.toPng))!;
    final image = img.decodePng(png)!;
    expect(image.width, 1600);
    expect(image.height, (1600 * c.padSize.height / c.padSize.width).round());
    final corner = image.getPixel(2, 2);
    expect([corner.r, corner.g, corner.b], [255, 255, 255]);
    expect(png.length, lessThan(2 * 1024 * 1024));
    expect(FakeSigningRepository.checkSignatureImage(png), isNull);
    // A white image is what a blank pad would give: the server's check refuses it.
    final white = img.Image(width: 1600, height: 900)..clear(img.ColorRgb8(255, 255, 255));
    expect(FakeSigningRepository.checkSignatureImage(Uint8List.fromList(img.encodePng(white))), 'blank');
    expect(FakeSigningRepository.checkSignatureImage(Uint8List.fromList([1, 2, 3])), 'bad_image');
  });
}
