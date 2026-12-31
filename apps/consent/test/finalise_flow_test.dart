import 'dart:typed_data';

import 'package:dental_consent/core/time/clinic_time.dart';
import 'package:dental_consent/features/auth/domain/auth_models.dart';
import 'package:dental_consent/features/auth/presentation/auth_controller.dart';
import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/consents/presentation/consent_routes.dart';
import 'package:dental_consent/features/lifecycle/data/fake_lifecycle_repository.dart';
import 'package:dental_consent/features/lifecycle/domain/lifecycle_models.dart';
import 'package:dental_consent/features/lifecycle/presentation/lifecycle_providers.dart';
import 'package:dental_consent/features/lifecycle/presentation/lifecycle_routes.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/signing/data/fake_signing_repository.dart';
import 'package:dental_consent/features/signing/domain/ink.dart';
import 'package:dental_consent/features/signing/domain/signing_models.dart';
import 'package:dental_consent/features/signing/presentation/signing_providers.dart';
import 'package:dental_consent/l10n/app_localizations.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/security/app_lock.dart';
import 'package:dl_core/security/biometrics.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_riverpod/misc.dart' show Override;
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';
import 'support/finalise_helpers.dart';
import 'support/signing_helpers.dart';

/// Phase 5 in the app (contract §12): the final approval on the doctor's review (happy path, the PDF failing and
/// retried, the GA consent first, employees without the button), the completion screen with the PDF and the
/// verification, the signed record's page with its withdrawal, addendum and corrected consent, the withdrawn and
/// superseded notices, cancel-session on leaving patient mode, and the staff password checked with verify-password.
/// The fake back end is checked against the contract's rules first. Synthetic data only.
void main() {
  late FakeConsentRepository consents;
  late FakeSigningRepository signing;
  late FakeLifecycleRepository lifecycle;
  late TestStaffVerifier verifier;
  late RecordingFileOpener opener;
  var staff = false;

  setUp(() {
    // Seeds: cs-1 root canal (adult), cs-2 extraction with GA (cs-3), cs-4 deep cleaning.
    consents = FakeConsentRepository(
      patient: (id) async => Patient(id: id, fullName: 'مريض تجريبي', nationalIdLast4: '4417'),
      scope: testConsentScope,
      latencyMs: 0,
    );
    staff = false;
    signing = FakeSigningRepository(consents: consents, latencyMs: 0, isDoctor: () => !staff);
    lifecycle = FakeLifecycleRepository(consents: consents, latencyMs: 0, isDoctor: () => !staff);
    verifier = TestStaffVerifier();
    opener = RecordingFileOpener();
  });

  ConsentStatus status(String id) => consents.record(id).consent.summary.status;

  Future<GoRouter> open(WidgetTester tester, String location, {Size size = phoneSize, List<Override> extra = const []}) => pumpFeature(
    tester,
    location: location,
    consents: consents,
    size: size,
    overrides: [
      signingRepositoryProvider.overrideWithValue(signing),
      lifecycleRepositoryProvider.overrideWithValue(lifecycle),
      staffVerifierProvider.overrideWithValue(verifier),
      fileOpenerProvider.overrideWithValue(opener),
      if (staff) authControllerProvider.overrideWith(_StaffAuth.new),
      ...extra,
    ],
  );

  Matcher apiError(String code) => throwsA(isA<ApiError>().having((e) => e.code, 'code', code));

  group('fake back end follows §12', () {
    test('finalize: the doctor only, the confirmed hash, the GA consent first; then signed with a stored, verifiable PDF', () async {
      await bringToReview(consents, signing, 'cs-2', seed: 1);
      final e = await signing.evidence('cs-2');
      staff = true;
      await expectLater(
        signing.finalize('cs-2', revisionNo: e.revisionNo, documentSha256: e.documentSha256!, idempotencyKey: 'a'),
        apiError('doctor_required'),
      );
      staff = false;
      await expectLater(signing.finalize('cs-2', revisionNo: e.revisionNo, documentSha256: '0' * 64, idempotencyKey: 'b'), apiError('document_changed'));
      await expectLater(signing.finalize('cs-2', revisionNo: 7, documentSha256: e.documentSha256!, idempotencyKey: 'c'), apiError('revision_conflict'));
      await expectLater(
        signing.finalize('cs-2', revisionNo: e.revisionNo, documentSha256: e.documentSha256!, idempotencyKey: 'd'),
        throwsA(isA<ApiError>().having((x) => x.code, 'code', 'ga_not_signed').having((x) => x.details['ga_consent_id'], 'ga', 'cs-3')),
      );
      await signAndFinalise(consents, signing, 'cs-3', seed: 2);
      expect(status('cs-3'), ConsentStatus.signed);

      final signed = await signing.finalize('cs-2', revisionNo: e.revisionNo, documentSha256: e.documentSha256!, idempotencyKey: 'e');
      expect(signed.summary.status, ConsentStatus.signed);
      expect(signed.verificationCode, matches(RegExp(r'^DCV-[0-9A-HJKMNP-TV-Z]{10}$')));
      expect(signed.signedAt, isNotNull);
      expect(signed.finalizedByName, 'د. اختبار');
      expect(signed.children.single.id, 'cs-3');
      // A replay of the same key answers the same record; the signature file is gone.
      final replay = await signing.finalize('cs-2', revisionNo: e.revisionNo, documentSha256: e.documentSha256!, idempotencyKey: 'e');
      expect(replay.verificationCode, signed.verificationCode);
      expect((await signing.evidence('cs-2')).signatureUrl, isNull);

      final files = await lifecycle.files('cs-2');
      expect(files.map((f) => f.kind), [ConsentFileKind.finalPdf, ConsentFileKind.jsonExport]);
      final pdf = await lifecycle.download(files.first);
      expect(String.fromCharCodes(pdf.take(5)), '%PDF-');
      expect(files.first.sha256, signed.pdfSha256);
      final v = await lifecycle.verification('cs-2');
      expect((v.matches, v.chainOk, v.verificationCode), (true, true, signed.verificationCode));
      final doc = await lifecycle.document('cs-2');
      expect(doc.signed?.verificationCode, signed.verificationCode);
      // Another byte in the stored file: the verification says so.
      consents.record('cs-2').signed!.pdf = Uint8List.fromList([...pdf, 0x20]);
      expect((await lifecycle.verification('cs-2')).matches, isFalse);
    });

    test('pdf_failed changes nothing and keeps the signature; verification before signing is consent_not_signed', () async {
      await bringToReview(consents, signing, 'cs-1', seed: 3);
      final e = await signing.evidence('cs-1');
      signing.failFinalize = 1;
      await expectLater(signing.finalize('cs-1', revisionNo: e.revisionNo, documentSha256: e.documentSha256!, idempotencyKey: 'x'), apiError('pdf_failed'));
      expect(status('cs-1'), ConsentStatus.awaitingDoctorFinalization);
      expect((await signing.evidence('cs-1')).signatureUrl, isNotNull);
      await expectLater(lifecycle.verification('cs-1'), apiError('consent_not_signed'));
      expect(await lifecycle.files('cs-1'), isEmpty);
      await signing.finalize('cs-1', revisionNo: e.revisionNo, documentSha256: e.documentSha256!, idempotencyKey: 'y');
      expect(status('cs-1'), ConsentStatus.signed);
    });

    test('cancel-session: back to draft from the patient steps only; verify-password', () async {
      await consents.preview('cs-1');
      await signing.present('cs-1', const SignatoryInput.patient());
      await signing.cancelSession('cs-1');
      expect(status('cs-1'), ConsentStatus.draft);
      await expectLater(signing.cancelSession('cs-1'), apiError('invalid_transition'));
      await expectLater(signing.verifyPassword('wrong'), apiError('password_incorrect'));
      await signing.verifyPassword('Demo-pass-2026');
    });

    test('withdrawal: signed parents only, one open at a time; once signed the parent is withdrawn', () async {
      await expectLater(lifecycle.withdrawal('cs-1'), apiError('consent_not_signed'));
      await signAndFinalise(consents, signing, 'cs-1', seed: 4);
      final w = await lifecycle.withdrawal('cs-1', reason: 'رغبة المريض');
      expect((w.summary.kind, w.summary.status, w.summary.parentId), (ConsentKind.withdrawal, ConsentStatus.draft, 'cs-1'));
      final header = consents.record(w.id).document.header;
      expect(header.parentNumber, consents.record('cs-1').consent.summary.number);
      expect(header.procedures, isEmpty);
      expect(consents.record(w.id).document.blocks.last.bodyAr, contains('رغبة المريض'));
      await expectLater(
        lifecycle.withdrawal('cs-1'),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'withdrawal_exists').having((e) => e.details['consent_id'], 'id', w.id)),
      );
      await signAndFinalise(consents, signing, w.id, seed: 5);
      expect(status('cs-1'), ConsentStatus.withdrawn);
      expect(consents.record('cs-1').consent.withdrawnAt, isNotNull);
      expect((await consents.get('cs-1')).children.single.status, ConsentStatus.signed);
    });

    test('addendum: text_ar and reason required; several allowed; the parent stays signed', () async {
      await signAndFinalise(consents, signing, 'cs-1', seed: 6);
      await expectLater(
        lifecycle.addendum('cs-1', const AddendumInput(textAr: ' ', reason: '')),
        throwsA(isA<ApiError>().having((e) => (e.details['codes'] as Map).keys.toSet(), 'fields', {'text_ar', 'reason'})),
      );
      final a = await lifecycle.addendum('cs-1', const AddendumInput(textAr: 'نص إضافي تجريبي', textEn: 'Synthetic extra text', reason: 'توضيح'));
      await lifecycle.addendum('cs-1', const AddendumInput(textAr: 'نص ثانٍ', reason: 'توضيح'));
      expect(a.summary.kind, ConsentKind.addendum);
      await signAndFinalise(consents, signing, a.id, seed: 7);
      expect(status('cs-1'), ConsentStatus.signed);
      expect((await consents.get('cs-1')).children, hasLength(2));
    });

    test('settled codes: parent_kind_not_allowed before consent_not_signed; confirmation_required before signature_required', () async {
      await signAndFinalise(consents, signing, 'cs-1', seed: 8);
      final w = await lifecycle.withdrawal('cs-1');
      // A withdrawal is no parent of a withdrawal, whatever its status.
      await expectLater(
        lifecycle.withdrawal(w.id),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'parent_kind_not_allowed').having((e) => e.details['kind'], 'kind', 'withdrawal')),
      );
      expect(consents.record(w.id).document.header.parentNumber, isNotNull);
      // A record presented but not yet confirmed.
      await consents.preview('cs-2');
      await signing.present('cs-2', const SignatoryInput.patient());
      final r = consents.record('cs-2').consent;
      consents.update('cs-2', (c) => c.copyWith(summary: c.summary.copyWith(status: ConsentStatus.awaitingDoctorFinalization)));
      await expectLater(
        signing.finalize('cs-2', revisionNo: r.currentRevisionNo, documentSha256: '0' * 64, idempotencyKey: 'k'),
        apiError('confirmation_required'),
      );
    });

    test('correction: the doctor only, one open at a time; once signed the old record is superseded', () async {
      await signAndFinalise(consents, signing, 'cs-1', seed: 8);
      final body = NewConsent(
        patientId: 'ignored',
        procedures: const [NewConsentProcedure(procedureId: 'pr-ENDO-RCT')],
      );
      staff = true;
      await expectLater(lifecycle.correction('cs-1', body, idempotencyKey: 'k1'), apiError('doctor_required'));
      staff = false;
      final c = await lifecycle.correction('cs-1', body, idempotencyKey: 'k1');
      expect(c.supersedesId, 'cs-1');
      expect(c.summary.patientId, consents.record('cs-1').consent.summary.patientId);
      await expectLater(lifecycle.correction('cs-1', body, idempotencyKey: 'k2'), apiError('correction_exists'));
      await signAndFinalise(consents, signing, c.id, seed: 9);
      final old = consents.record('cs-1').consent;
      expect((old.summary.status, old.supersededById), (ConsentStatus.superseded, c.id));
    });
  });

  group('helpers', () {
    test('the exported signature stays 300–2,000 px high whatever the pad', () {
      final flat = SignatureImageRules.exportGeometry(400, 40);
      expect((flat.width, flat.height), (1600, 300));
      expect(flat.dy, greaterThan(0), reason: 'white space above and below');
      final tall = SignatureImageRules.exportGeometry(400, 800);
      expect((tall.width, tall.height, tall.scale, tall.dx), (1600, 2000, 2.5, 300));
      final normal = SignatureImageRules.exportGeometry(400, 200);
      expect((normal.height, normal.scale, normal.dx, normal.dy), (800, 4.0, 0, 0));
    });

    test('times in the clinic zone: Riyadh by default, fixed offsets, no DST', () {
      final t = DateTime.utc(2026, 12, 19, 11, 5);
      expect(ClinicTime.format(t, 'Asia/Riyadh'), '2026-12-19  14:05');
      expect(ClinicTime.format(t, 'Asia/Dubai'), '2026-12-19  15:05');
      expect(ClinicTime.format(t, 'Mars/Olympus'), '2026-12-19  14:05');
      expect(ClinicTime.date(DateTime.utc(2026, 12, 19, 22), null), '2026-12-20');
      expect(ClinicTime.offsetLabel('Asia/Riyadh'), '+03:00');
    });

    test('a correction body is a create body without patient_id', () {
      final body = correctionBody(
        const NewConsent(
          patientId: 'p-1',
          procedures: [NewConsentProcedure(procedureId: 'pr-1')],
        ),
      );
      expect(body.containsKey('patient_id'), isFalse);
      expect(body['kind'], 'treatment');
    });
  });

  testWidgets('finalise: the document text, confirm, staff lock, progress, then the completion screen with the PDF and the verification', (tester) async {
    signing = FakeSigningRepository(consents: consents, latencyMs: 0, finalizeLatencyMs: 1500);
    await bringToReview(consents, signing, 'cs-1', seed: 11);
    final router = await open(tester, ConsentRoutes.review('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('review-signature-image')));
    expect(find.textContaining('المرحلة الخامسة'), findsNothing);
    // The text the patient confirmed, from GET …/document, after the review; times in the clinic's zone.
    await tester.scrollUntilVisible(find.byKey(const Key('consent-header')), 300, scrollable: find.byType(Scrollable).first);
    expect(lifecycle.calls, contains('document'));
    expect(find.textContaining('+03:00'), findsOneWidget);

    await tester.tap(find.byKey(const Key('review-finalise')));
    await pumpUntil(tester, find.byKey(const Key('finalise-confirm')));
    expect(verifier.asked, 0, reason: 'the lock comes after the confirmation');
    await tester.tap(find.byKey(const Key('finalise-confirm')));
    await pumpUntil(tester, find.byKey(const Key('finalise-progress')));
    expect(verifier.asked, 1);
    expect(find.text('جارٍ إنشاء الملف النهائي…'), findsOneWidget);
    await pumpUntil(tester, find.byKey(const Key('final-done')));
    expect(router.routerDelegate.currentConfiguration.uri.path, LifecycleRoutes.done('cs-1'));
    expect(status('cs-1'), ConsentStatus.signed);
    final code = consents.record('cs-1').consent.verificationCode!;
    expect(find.textContaining(code), findsOneWidget);
    expect(find.textContaining(consents.record('cs-1').consent.summary.number), findsOneWidget);

    await tester.tap(find.byKey(const Key('final-open-pdf')));
    await pumpUntil(tester, find.byKey(const Key('final-open-pdf')));
    await tester.pump(const Duration(milliseconds: 200));
    expect(opener.opened.single.fileName, '${consents.record('cs-1').consent.summary.number}.pdf');
    expect(opener.opened.single.mimeType, 'application/pdf');
    expect(String.fromCharCodes(opener.opened.single.bytes.take(5)), '%PDF-');

    await tester.tap(find.byKey(const Key('final-verify')));
    await pumpUntil(tester, find.byKey(const Key('verification-ok')));
    expect(find.text('الملف مطابق'), findsOneWidget);
    expect(lifecycle.calls, contains('verification'));
  });

  testWidgets('pdf_failed: nothing signed, the signature kept, a retry goes through', (tester) async {
    await bringToReview(consents, signing, 'cs-1', seed: 12);
    signing.failFinalize = 1;
    await open(tester, ConsentRoutes.review('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('review-finalise')));
    await tester.tap(find.byKey(const Key('review-finalise')));
    await pumpUntil(tester, find.byKey(const Key('finalise-confirm')));
    await tester.tap(find.byKey(const Key('finalise-confirm')));
    await pumpUntil(tester, find.byKey(const Key('finalise-error')));
    expect(find.text('لم يُعتمد الإقرار بعد ولم يتغيّر شيء، والتوقيع محفوظ. يمكنك المحاولة مرة أخرى الآن.'), findsOneWidget);
    expect(status('cs-1'), ConsentStatus.awaitingDoctorFinalization);
    expect((await signing.evidence('cs-1')).signatureUrl, isNotNull);
    await tester.tap(find.byKey(const Key('finalise-retry')));
    await pumpUntil(tester, find.byKey(const Key('final-done')));
    expect(status('cs-1'), ConsentStatus.signed);
    expect(signing.calls.where((c) => c == 'finalize'), hasLength(2));
    expect(verifier.asked, 1, reason: 'the retry needs no second unlock');
  });

  testWidgets('a treatment with GA: the GA consent must be signed first, and can be opened from the message', (tester) async {
    await bringToReview(consents, signing, 'cs-2', seed: 13);
    await open(tester, ConsentRoutes.review('cs-2'));
    await pumpUntil(tester, find.byKey(const Key('review-finalise')));
    await tester.tap(find.byKey(const Key('review-finalise')));
    await pumpUntil(tester, find.byKey(const Key('finalise-confirm')));
    await tester.tap(find.byKey(const Key('finalise-confirm')));
    await pumpUntil(tester, find.byKey(const Key('finalise-open-ga')));
    expect(find.text('يجب توقيع إقرار التخدير العام المرتبط واعتماده قبل اعتماد هذا الإقرار.'), findsOneWidget);
    expect(status('cs-2'), ConsentStatus.awaitingDoctorFinalization);
    await tester.tap(find.byKey(const Key('finalise-open-ga')));
    await pumpUntil(tester, find.byKey(const Key('consent-detail')));
    expect(find.textContaining(consents.record('cs-3').consent.summary.number), findsWidgets);
  });

  testWidgets('an employee sees the review without the final approval or send-back', (tester) async {
    staff = true;
    await bringToReview(consents, signing, 'cs-1', seed: 14);
    await open(tester, ConsentRoutes.review('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('review-signature-image')));
    expect(find.byKey(const Key('review-finalise')), findsNothing);
    expect(find.byKey(const Key('review-send-back')), findsNothing);
    expect(find.text('الإرسال للتعديل والاعتماد للطبيب فقط.'), findsOneWidget);
  });

  testWidgets('a signed record: files, verification, linked records and the three actions; withdrawal opens its preview', (tester) async {
    await signAndFinalise(consents, signing, 'cs-1', seed: 15);
    final router = await open(tester, ConsentRoutes.detail('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('signed-details')));
    expect(find.textContaining(consents.record('cs-1').consent.verificationCode!), findsOneWidget);
    await tester.scrollUntilVisible(find.byKey(const Key('record-correction')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('record-withdraw')), findsOneWidget);
    expect(find.byKey(const Key('record-addendum')), findsOneWidget);

    await tester.ensureVisible(find.byKey(const Key('final-open-json')));
    await tester.tap(find.byKey(const Key('final-open-json')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(opener.opened.single.fileName, endsWith('.json'));

    await tester.ensureVisible(find.byKey(const Key('record-withdraw')));
    await tester.tap(find.byKey(const Key('record-withdraw')));
    await pumpUntil(tester, find.byKey(const Key('withdraw-reason')));
    await tester.enterText(find.byKey(const Key('withdraw-reason')), 'رغبة المريض');
    await tester.tap(find.byKey(const Key('withdraw-submit')));
    await pumpUntil(tester, find.byKey(const Key('consent-present')));
    final w = consents.records.last.consent;
    expect(w.summary.kind, ConsentKind.withdrawal);
    expect(router.routerDelegate.currentConfiguration.uri.path, ConsentRoutes.preview(w.id));
    expect(find.byKey(const Key('consent-header-parent')), findsOneWidget);
    expect(lifecycle.calls, contains('withdrawal'));

    // A second withdrawal while this one is open is refused, with a way to it.
    await tester.pump(const Duration(seconds: 5));
    router.go(LifecycleRoutes.withdraw('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('withdraw-submit')));
    await tester.tap(find.byKey(const Key('withdraw-submit')));
    await pumpUntil(tester, find.byKey(const Key('follow-up-open-existing')));
    expect(find.text('يوجد سحب موافقة لهذا الإقرار لم يكتمل بعد.'), findsOneWidget);
  });

  testWidgets('addendum: Arabic text and reason are required; the new addendum opens its preview', (tester) async {
    await signAndFinalise(consents, signing, 'cs-1', seed: 16);
    final router = await open(tester, LifecycleRoutes.addendum('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('addendum-submit')));
    await tester.tap(find.byKey(const Key('addendum-submit')));
    await tester.pump();
    expect(find.text('مطلوب'), findsNWidgets(2));
    expect(lifecycle.calls, isEmpty);
    await tester.enterText(find.byKey(const Key('addendum-text-ar')), 'يُضاف موعد مراجعة بعد أسبوعين.');
    await tester.enterText(find.byKey(const Key('addendum-reason')), 'توضيح للمريض');
    await tester.tap(find.byKey(const Key('addendum-submit')));
    await pumpUntil(tester, find.byKey(const Key('consent-present')));
    final a = consents.records.last;
    expect(a.consent.summary.kind, ConsentKind.addendum);
    expect(a.document.blocks.last.bodyAr, 'يُضاف موعد مراجعة بعد أسبوعين.');
    expect(router.routerDelegate.currentConfiguration.uri.path, ConsentRoutes.preview(a.consent.id));
  });

  testWidgets('a corrected consent: the wizard prefilled with the same patient and procedures, sent to /correction', (tester) async {
    await signAndFinalise(consents, signing, 'cs-1', seed: 17);
    await open(tester, ConsentRoutes.detail('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('signed-details')));
    await tester.scrollUntilVisible(find.byKey(const Key('record-correction')), 200, scrollable: find.byType(Scrollable).first);
    await tester.ensureVisible(find.byKey(const Key('record-correction')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('record-correction')));
    await pumpUntil(tester, find.byKey(const Key('wizard-correction-banner')));
    expect(find.byKey(const Key('wizard-step-type')), findsOneWidget);
    for (var i = 0; i < 6 && find.byKey(const Key('wizard-create')).evaluate().isEmpty; i++) {
      await tester.tap(find.byKey(const Key('wizard-next')));
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(find.text('علاج قناة الجذر'), findsWidgets, reason: 'the procedure came along');
    await tester.tap(find.byKey(const Key('wizard-create')));
    await pumpUntil(tester, find.byKey(const Key('consent-present')));
    final c = consents.records.last.consent;
    expect(lifecycle.calls, contains('correction'));
    expect(c.supersedesId, 'cs-1');
    expect(c.procedures.single.placeholders.tooth, '36');
    expect(find.textContaining(c.summary.number), findsWidgets, reason: 'its preview is open');
  });

  testWidgets('an employee has no corrected consent; withdrawn and superseded records say so and link the newer one', (tester) async {
    await signAndFinalise(consents, signing, 'cs-1', seed: 18);
    final w = await lifecycle.withdrawal('cs-1');
    await signAndFinalise(consents, signing, w.id, seed: 19);
    await signAndFinalise(consents, signing, 'cs-4', seed: 20);
    final c = await lifecycle.correction(
      'cs-4',
      const NewConsent(
        patientId: '-',
        procedures: [NewConsentProcedure(procedureId: 'pr-ENDO-RCT')],
      ),
      idempotencyKey: 'k',
    );
    await signAndFinalise(consents, signing, c.id, seed: 21);

    final router = await open(tester, ConsentRoutes.detail('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('record-withdrawn')));
    expect(find.byKey(const Key('record-actions')), findsNothing, reason: 'a withdrawn consent takes no new follow-ups');
    await tester.tap(find.byKey(const Key('record-withdrawn-open')));
    await pumpUntil(tester, find.byKey(const Key('record-follow-up-parent')));
    expect(find.textContaining(w.summary.number), findsWidgets);

    router.go(ConsentRoutes.detail('cs-4'));
    await pumpUntil(tester, find.byKey(const Key('record-superseded')));
    await tester.tap(find.byKey(const Key('record-superseded-open')));
    await pumpUntil(tester, find.byKey(const Key('record-supersedes')));
    expect(find.textContaining(c.summary.number), findsWidgets);
  });

  testWidgets('an employee on a signed record: withdrawal and addendum, no corrected consent', (tester) async {
    await signAndFinalise(consents, signing, 'cs-1', seed: 22);
    staff = true;
    await open(tester, ConsentRoutes.detail('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('signed-details')));
    await tester.scrollUntilVisible(find.byKey(const Key('record-addendum')), 200, scrollable: find.byType(Scrollable).first);
    expect(find.byKey(const Key('record-withdraw')), findsOneWidget);
    expect(find.byKey(const Key('record-correction')), findsNothing);
  });

  testWidgets('leaving patient mode before the confirmation cancels the session after the staff unlock', (tester) async {
    await open(tester, ConsentRoutes.preview('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('consent-present')));
    await tester.tap(find.byKey(const Key('consent-present')));
    await pumpUntil(tester, find.byKey(const Key('signatory-start')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.scrollUntilVisible(
      find.byKey(const Key('signatory-start')),
      200,
      scrollable: find.descendant(of: find.byKey(const Key('signatory-form')), matching: find.byType(Scrollable)).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('signatory-start')));
    await pumpUntil(tester, find.byKey(const Key('patient-mode-exit')));
    expect(status('cs-1'), ConsentStatus.awaitingPatientReview);
    verifier.allow = false;
    await tester.tap(find.byKey(const Key('patient-mode-exit')));
    await tester.pump();
    expect(signing.calls, isNot(contains('cancel-session')), reason: 'nothing happens without the unlock');
    verifier.allow = true;
    await tester.tap(find.byKey(const Key('patient-mode-exit')));
    await pumpUntil(tester, find.byKey(const Key('consent-detail-preview')));
    expect(signing.calls.last, 'cancel-session');
    expect(status('cs-1'), ConsentStatus.draft);
  });

  testWidgets('a session left open can be cancelled from the record page', (tester) async {
    await consents.preview('cs-1');
    await signing.present('cs-1', const SignatoryInput.patient());
    await open(tester, ConsentRoutes.detail('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('record-cancel-session')));
    await tester.tap(find.byKey(const Key('record-cancel-session')));
    await pumpUntil(tester, find.byKey(const Key('cancel-session-confirm')));
    await tester.tap(find.byKey(const Key('cancel-session-confirm')));
    await pumpUntil(tester, find.byKey(const Key('consent-detail-preview')));
    expect(status('cs-1'), ConsentStatus.draft);
  });

  testWidgets('the staff password fallback checks POST /dc/me/verify-password, not a new sign-in', (tester) async {
    bool? result;
    await tester.pumpWidget(
      ProviderScope(
        overrides: [
          signingRepositoryProvider.overrideWithValue(signing),
          authControllerProvider.overrideWith(_DoctorAuth.new),
          biometricsProvider.overrideWithValue(const NoBiometrics()),
          lockSettingsProvider.overrideWithValue(MemoryLockSettings(false)),
        ],
        child: MaterialApp(
          locale: const Locale('ar'),
          supportedLocales: AppLocalizations.supportedLocales,
          localizationsDelegates: const [AppLocalizations.delegate, ...GlobalMaterialLocalizations.delegates],
          home: Consumer(
            builder: (context, ref, _) => Scaffold(
              body: Center(
                child: TextButton(
                  key: const Key('ask'),
                  onPressed: () async => result = await ref.read(staffVerifierProvider).verify(context),
                  child: const Text('ask'),
                ),
              ),
            ),
          ),
        ),
      ),
    );
    await tester.tap(find.byKey(const Key('ask')));
    await pumpUntil(tester, find.byKey(const Key('staff-verify-password')));
    await tester.enterText(find.byKey(const Key('staff-verify-password')), 'wrong-pass');
    await tester.tap(find.byKey(const Key('staff-verify-submit')));
    await tester.pump(const Duration(milliseconds: 100));
    expect(find.text('كلمة المرور غير صحيحة.'), findsOneWidget);
    expect(result, isNull);
    await tester.enterText(find.byKey(const Key('staff-verify-password')), 'Demo-pass-2026');
    await tester.tap(find.byKey(const Key('staff-verify-submit')));
    await tester.pump(const Duration(milliseconds: 300));
    expect(result, isTrue);
    expect(signing.calls, ['verify-password', 'verify-password']);
  });
}

class _StaffAuth extends AuthController {
  @override
  Session? build() => const Session(phone: '0500000077', role: SessionRole.clinicStaff, name: 'موظف تجريبي');
}

class _DoctorAuth extends AuthController {
  @override
  Session? build() => const Session(phone: '0500000001');
}
