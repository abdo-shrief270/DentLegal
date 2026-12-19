import 'dart:math' as math;

import 'package:dental_consent/features/signing/presentation/staff_verifier.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';

/// Draws a signature-like wave across most of the pad found by [pad], with [kind] (touch, stylus or mouse).
Future<void> drawSignature(
  WidgetTester tester, {
  Finder? pad,
  PointerDeviceKind kind = PointerDeviceKind.touch,
  double from = 0.12,
  double span = 0.76,
  int pointer = 1,
}) async {
  final rect = tester.getRect(pad ?? find.byKey(const Key('signature-pad')));
  Offset at(double t) => rect.topLeft + Offset(rect.width * (from + span * t), rect.height * (0.55 - 0.22 * math.sin(t * math.pi * 4)));
  final gesture = await tester.startGesture(at(0), kind: kind, pointer: pointer, buttons: kPrimaryButton);
  for (var i = 1; i <= 48; i++) {
    await gesture.moveTo(at(i / 48));
    await tester.pump(const Duration(milliseconds: 8));
  }
  await gesture.up();
  if (kind == PointerDeviceKind.mouse) await gesture.removePointer();
  await tester.pump();
}

/// Lets the engine finish work started in the fake zone (PNG export, image decoding), then pumps.
Future<void> settleReal(WidgetTester tester, {int rounds = 6}) async {
  for (var i = 0; i < rounds; i++) {
    await tester.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 150)));
    await tester.pump(const Duration(milliseconds: 50));
  }
}

/// The staff lock, answered by the test.
class TestStaffVerifier implements StaffVerifier {
  TestStaffVerifier({this.allow = true});

  bool allow;
  int asked = 0;

  @override
  Future<bool> verify(BuildContext context) async {
    asked++;
    return allow;
  }
}
