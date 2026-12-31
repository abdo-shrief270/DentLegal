import 'package:dental_consent/features/auth/domain/auth_models.dart';
import 'package:dental_consent/features/auth/presentation/auth_controller.dart';
import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/consents/presentation/consent_routes.dart';
import 'package:dental_consent/features/lifecycle/data/fake_lifecycle_repository.dart';
import 'package:dental_consent/features/lifecycle/presentation/lifecycle_providers.dart';
import 'package:dental_consent/features/lifecycle/presentation/lifecycle_routes.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/signing/data/fake_signing_repository.dart';
import 'package:dental_consent/features/signing/presentation/signing_providers.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';
import 'support/finalise_helpers.dart';
import 'support/signing_helpers.dart';

/// Optional witnesses (contract §11.1) in the app: the fake back end's rules first, then the doctor's review (add a
/// witness who types a name and signs on the pad, the list with each drawing, the limit of two, remove), an employee
/// adding one, and the signed record listing them after the final approval. Synthetic data only.
void main() {
  late FakeConsentRepository consents;
  late FakeSigningRepository signing;
  late FakeLifecycleRepository lifecycle;
  late TestStaffVerifier verifier;
  var staff = false;

  setUp(() {
    consents = FakeConsentRepository(
      patient: (id) async => Patient(id: id, fullName: 'مريض تجريبي', nationalIdLast4: '4417'),
      scope: testConsentScope,
      latencyMs: 0,
    );
    staff = false;
    signing = FakeSigningRepository(consents: consents, latencyMs: 0, isDoctor: () => !staff);
    lifecycle = FakeLifecycleRepository(consents: consents, latencyMs: 0, isDoctor: () => !staff);
    verifier = TestStaffVerifier();
  });

  Matcher apiError(String code) => throwsA(isA<ApiError>().having((e) => e.code, 'code', code));

  Future<GoRouter> open(WidgetTester tester, String location) => pumpFeature(
    tester,
    location: location,
    consents: consents,
    overrides: [
      signingRepositoryProvider.overrideWithValue(signing),
      lifecycleRepositoryProvider.overrideWithValue(lifecycle),
      staffVerifierProvider.overrideWithValue(verifier),
      if (staff) authControllerProvider.overrideWith(_StaffAuth.new),
    ],
  );

  group('fake back end follows §11.1', () {
    test('up to two witnesses while the doctor reviews; checked like the signature; frozen and kept on finalisation', () async {
      await consents.preview('cs-1');
      await expectLater(signing.addWitness('cs-1', fullName: 'شاهد', png: signaturePng(40)), apiError('invalid_state'));
      await bringToReview(consents, signing, 'cs-1', seed: 41);

      await expectLater(signing.addWitness('cs-1', fullName: '  ', png: signaturePng(42)), apiError('validation_failed'));
      await expectLater(
        signing.addWitness('cs-1', fullName: 'شاهد', png: signaturePng(41)),
        apiError('signature_invalid'),
        reason: "the signatory's drawing",
      );
      final first = await signing.addWitness('cs-1', fullName: '  شاهد   أول ', png: signaturePng(43));
      expect(first.fullName, 'شاهد أول');
      // The same drawing again is the same witness.
      expect((await signing.addWitness('cs-1', fullName: 'شاهد أول', png: signaturePng(43))).id, first.id);
      final second = await signing.addWitness('cs-1', fullName: 'شاهد ثانٍ', png: signaturePng(44));
      await expectLater(signing.addWitness('cs-1', fullName: 'شاهد ثالث', png: signaturePng(45)), apiError('witness_limit'));

      final e = await signing.evidence('cs-1');
      expect(e.witnesses.map((w) => w.witness.id), [first.id, second.id]);
      expect(e.witnesses.every((w) => w.signatureUrl!.startsWith('data:image/png;base64,')), isTrue);
      expect((await consents.get('cs-1')).witnesses.map((w) => w.fullName), ['شاهد أول', 'شاهد ثانٍ']);

      await signing.removeWitness('cs-1', first.id);
      await expectLater(signing.removeWitness('cs-1', first.id), apiError('not_found'));
      final third = await signing.addWitness('cs-1', fullName: 'شاهد ثالث', png: signaturePng(45));

      await signing.finalize('cs-1', revisionNo: e.revisionNo, documentSha256: e.documentSha256!, idempotencyKey: 'w');
      final signed = await consents.get('cs-1');
      expect(signed.witnesses.map((w) => w.id), [second.id, third.id], reason: 'in the order added');
      expect((await signing.evidence('cs-1')).witnesses.every((w) => w.signatureUrl == null), isTrue, reason: 'drawings deleted');
      await expectLater(signing.removeWitness('cs-1', second.id), apiError('invalid_state'));
      await expectLater(signing.addWitness('cs-1', fullName: 'شاهد', png: signaturePng(46)), apiError('invalid_state'));
    });

    test('send-back discards the witnesses', () async {
      await bringToReview(consents, signing, 'cs-1', seed: 47);
      await signing.addWitness('cs-1', fullName: 'شاهد', png: signaturePng(48));
      await signing.sendBack('cs-1');
      expect((await consents.get('cs-1')).witnesses, isEmpty);
    });
  });

  Future<void> addWitnessOnDevice(WidgetTester tester, String name) async {
    await tester.ensureVisible(find.byKey(const Key('witness-add')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('witness-add')));
    await pumpUntil(tester, find.byKey(const Key('witness-capture')));
    await tester.enterText(find.byKey(const Key('witness-name')), name);
    await tester.pump();
    await drawSignature(tester);
    await tester.ensureVisible(find.byKey(const Key('signature-confirm')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signature-confirm')));
    await settleReal(tester);
    await pumpUntil(tester, find.byKey(const Key('doctor-review')));
    await settleReal(tester, rounds: 2);
  }

  testWidgets('the doctor review: add two witnesses who sign on the pad, the limit, remove one; then finalise and see them on the record', (tester) async {
    await bringToReview(consents, signing, 'cs-1', seed: 50);
    final router = await open(tester, ConsentRoutes.review('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('review-signature-image')));
    await tester.scrollUntilVisible(find.byKey(const Key('witness-add')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('witnesses-empty')), findsOneWidget);
    expect(find.text('0 من 2'), findsOneWidget);

    // A name is required before the drawing goes anywhere.
    await tester.ensureVisible(find.byKey(const Key('witness-add')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('witness-add')));
    await pumpUntil(tester, find.byKey(const Key('witness-capture')));
    expect(find.text('إضافة شاهد'), findsWidgets);
    expect(find.text('توقيع الشاهد'), findsOneWidget);
    await drawSignature(tester);
    await tester.ensureVisible(find.byKey(const Key('signature-confirm')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signature-confirm')));
    await settleReal(tester);
    await pumpUntil(tester, find.text('اكتب اسم الشاهد.'));
    expect(signing.calls.where((c) => c == 'witness-add'), isEmpty);
    await tester.enterText(find.byKey(const Key('witness-name')), 'شاهد تجريبي أول');
    await tester.pump();
    await tester.ensureVisible(find.byKey(const Key('signature-confirm')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signature-confirm')));
    await settleReal(tester);
    await pumpUntil(tester, find.byKey(const Key('doctor-review')));
    await settleReal(tester, rounds: 2);

    final first = consents.record('cs-1').consent.witnesses.single;
    expect(first.fullName, 'شاهد تجريبي أول');
    await pumpUntil(tester, find.byKey(Key('witness-${first.id}')));
    expect(find.byKey(Key('witness-signature-${first.id}')), findsOneWidget);
    expect(find.text('1 من 2'), findsOneWidget);

    await addWitnessOnDevice(tester, 'شاهد تجريبي ثانٍ');
    await pumpUntil(tester, find.text('2 من 2'));
    expect(find.byKey(const Key('witness-add')), findsNothing, reason: 'at most two');

    // Remove the first, after a confirmation.
    await tester.ensureVisible(find.byKey(Key('witness-remove-${first.id}')));
    await tester.pump();
    await tester.tap(find.byKey(Key('witness-remove-${first.id}')));
    await pumpUntil(tester, find.byKey(const Key('witness-remove-confirm')));
    await tester.tap(find.byKey(const Key('witness-remove-confirm')));
    await pumpUntil(tester, find.text('1 من 2'));
    expect(find.byKey(Key('witness-${first.id}')), findsNothing);
    expect(find.byKey(const Key('witness-add')), findsOneWidget);
    expect(consents.record('cs-1').consent.witnesses.single.fullName, 'شاهد تجريبي ثانٍ');

    // The final approval keeps the confirmed hash; the signed record lists the witness.
    await tester.tap(find.byKey(const Key('review-finalise')));
    await pumpUntil(tester, find.byKey(const Key('finalise-confirm')));
    await tester.tap(find.byKey(const Key('finalise-confirm')));
    await pumpUntil(tester, find.byKey(const Key('final-done')));
    expect(consents.record('cs-1').consent.summary.status, ConsentStatus.signed);
    expect(router.routerDelegate.currentConfiguration.uri.path, LifecycleRoutes.done('cs-1'));

    // Let the transition to the completion screen finish first.
    await tester.pump(const Duration(seconds: 1));
    router.go(ConsentRoutes.detail('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('signed-details')));
    await tester.scrollUntilVisible(find.byKey(const Key('record-witnesses')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.text('شاهد تجريبي ثانٍ'), findsOneWidget);
    expect(find.text('شاهد تجريبي أول'), findsNothing);
    expect(find.byKey(const Key('witness-add')), findsNothing);
  });

  testWidgets('an employee adds a witness from the review; the server limit and errors are shown on the capture page', (tester) async {
    staff = true;
    await bringToReview(consents, signing, 'cs-1', seed: 60);
    await signing.addWitness('cs-1', fullName: 'شاهد سابق', png: signaturePng(61));
    await open(tester, ConsentRoutes.review('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('review-signature-image')));
    await tester.scrollUntilVisible(find.byKey(const Key('witness-add')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('review-finalise')), findsNothing);
    expect(find.text('شاهد سابق'), findsOneWidget);

    // Another device fills the second slot meanwhile: the capture page says so and stays open.
    await tester.ensureVisible(find.byKey(const Key('witness-add')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('witness-add')));
    await pumpUntil(tester, find.byKey(const Key('witness-capture')));
    await signing.addWitness('cs-1', fullName: 'شاهد من جهاز آخر', png: signaturePng(62));
    await tester.enterText(find.byKey(const Key('witness-name')), 'شاهد تجريبي');
    await drawSignature(tester);
    await tester.ensureVisible(find.byKey(const Key('signature-confirm')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signature-confirm')));
    await settleReal(tester);
    await pumpUntil(tester, find.byKey(const Key('witness-error')));
    expect(find.text('يمكن إضافة شاهدَين على الأكثر. احذف أحدهما لإضافة غيره.'), findsOneWidget);
    expect(find.byKey(const Key('witness-capture')), findsOneWidget);
  });
}

class _StaffAuth extends AuthController {
  @override
  Session? build() => const Session(phone: '0500000077', role: SessionRole.clinicStaff, name: 'موظف تجريبي');
}
