import 'package:material_ui/material_ui.dart';
import 'package:riverpod_annotation/riverpod_annotation.dart';

import '../../ocr/presentation/ocr_flow_page.dart';
import '../domain/identity_capture.dart';

part 'identity_capture_provider.g.dart';

/// How the wizard reads the examination sheet: the OCR capture flow.
@Riverpod(keepAlive: true)
IdentityCapture identityCapture(Ref ref) => const OcrIdentityCapture();

/// The default [IdentityCapture]: the examination-sheet flow of `features/ocr`.
class OcrIdentityCapture implements IdentityCapture {
  const OcrIdentityCapture();

  @override
  Future<IdentityResult?> capture(BuildContext context) => captureIdentity(context);
}
