import 'dart:math' as math;
import 'dart:typed_data';

import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/lifecycle/presentation/file_opener.dart';
import 'package:dental_consent/features/signing/data/fake_signing_repository.dart';
import 'package:dental_consent/features/signing/domain/document_hash.dart';
import 'package:dental_consent/features/signing/domain/signing_models.dart';
import 'package:image/image.dart' as img;

/// A signature-like wave on white, 1,600 × 600 px, that the fake server accepts. Each [seed] draws a different one
/// (an identical image would be refused as `reused`).
Uint8List signaturePng(int seed) {
  final image = img.Image(width: 1600, height: 600)..clear(img.ColorRgb8(255, 255, 255));
  final black = img.ColorRgb8(0, 0, 0);
  var last = (x: 160, y: 300);
  for (var i = 1; i <= 120; i++) {
    final t = i / 120;
    final p = (x: 160 + (1280 * t).round(), y: (300 - 150 * math.sin(t * math.pi * (4 + seed % 5) + seed)).round());
    img.drawLine(image, x1: last.x, y1: last.y, x2: p.x, y2: p.y, color: black, thickness: 9);
    last = p;
  }
  return Uint8List.fromList(img.encodePng(image));
}

/// Takes a draft through the §11 session on the fakes, as the patient: preview, present, read, sign, confirm. The record
/// ends `awaiting_doctor_finalization`.
Future<void> bringToReview(FakeConsentRepository consents, FakeSigningRepository signing, String id, {required int seed}) async {
  await consents.preview(id);
  final p = await signing.present(id, const SignatoryInput.patient());
  final sha = DocumentHash.ofJson(p.documentJson);
  final rev = p.document.revisionNo;
  await signing.reviewComplete(id, revisionNo: rev, documentSha256: sha);
  await signing.uploadSignature(id, png: signaturePng(seed), revisionNo: rev);
  await signing.confirm(id, revisionNo: rev, documentSha256: sha);
}

/// [bringToReview], then the doctor's final approval with the confirmed revision and hash.
Future<void> signAndFinalise(FakeConsentRepository consents, FakeSigningRepository signing, String id, {required int seed}) async {
  await bringToReview(consents, signing, id, seed: seed);
  final e = await signing.evidence(id);
  await signing.finalize(id, revisionNo: e.revisionNo, documentSha256: e.documentSha256!, idempotencyKey: 'k-$id-$seed');
}

/// Records what would have been opened or shared, with its bytes.
class RecordingFileOpener implements FileOpener {
  final List<({String url, String fileName, String mimeType, Uint8List bytes})> opened = [];

  @override
  Future<void> open({required String url, required Future<Uint8List> Function() bytes, required String fileName, required String mimeType}) async {
    opened.add((url: url, fileName: fileName, mimeType: mimeType, bytes: await bytes()));
  }
}
