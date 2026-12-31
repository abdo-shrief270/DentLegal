import 'package:material_ui/material_ui.dart';

import '../../ocr/domain/ocr_models.dart';

export '../../ocr/domain/ocr_models.dart' show IdentityResult, IdentitySource;

/// The «قراءة ورقة الفحص» entry point of the wizard's patient step: hands back the patient (always created or linked
/// by then), the confirmed reading job and how the identity was established; null when the user backed out. The
/// examination-sheet flow (`features/ocr`) is the default implementation, through `identityCaptureProvider`; tests
/// override it.
abstract interface class IdentityCapture {
  Future<IdentityResult?> capture(BuildContext context);
}
