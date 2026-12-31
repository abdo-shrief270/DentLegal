import 'dart:typed_data';

import 'package:dental_consent/features/consents/data/fake_consent_repository.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/consents/presentation/consent_routes.dart';
import 'package:dental_consent/features/lifecycle/data/fake_lifecycle_repository.dart';
import 'package:dental_consent/features/lifecycle/presentation/lifecycle_providers.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/signing/data/fake_signing_repository.dart';
import 'package:dental_consent/features/signing/domain/document_hash.dart';
import 'package:dental_consent/features/signing/domain/signing_models.dart';
import 'package:dental_consent/features/signing/presentation/signing_providers.dart';
import 'package:dental_consent/features/signing/presentation/signing_routes.dart';
import 'package:dental_consent/l10n/app_localizations.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:go_router/go_router.dart';
import 'package:image/image.dart' as img;
import 'package:material_ui/material_ui.dart';

import 'support/feature_harness.dart';
import 'support/signing_helpers.dart';

/// The patient signing session (contract §11) on the fakes: the happy path to the doctor's review and send-back, a
/// decline, a blank signature refused, the checkbox gating, a minor needing a guardian, a stale revision, the staff
/// lock, and the iPad layout. The fake back end itself is checked against the contract's error codes first.
void main() {
  late FakeConsentRepository consents;
  late FakeSigningRepository signing;
  late TestStaffVerifier verifier;

  setUp(() {
    // Seeds: cs-1 root canal (adult), cs-2 extraction with GA (cs-3), cs-4 deep cleaning.
    consents = FakeConsentRepository(
      patient: (id) async => Patient(id: id, fullName: 'مريض تجريبي', nationalIdLast4: '4417'),
      scope: testConsentScope,
      latencyMs: 0,
    );
    signing = FakeSigningRepository(consents: consents, latencyMs: 0);
    verifier = TestStaffVerifier();
  });

  ConsentStatus status(String id) => consents.record(id).consent.summary.status;

  Future<GoRouter> open(WidgetTester tester, String location, {Size size = phoneSize, Locale locale = const Locale('ar')}) => pumpFeature(
    tester,
    location: location,
    consents: consents,
    size: size,
    locale: locale,
    overrides: [
      signingRepositoryProvider.overrideWithValue(signing),
      staffVerifierProvider.overrideWithValue(verifier),
      lifecycleRepositoryProvider.overrideWithValue(FakeLifecycleRepository(consents: consents, latencyMs: 0)),
    ],
  );

  /// From the preview (which records `preview_opened`), «عرض على المريض», the patient as signatory, start.
  Future<GoRouter> startAsPatient(WidgetTester tester, {String id = 'cs-1', Size size = phoneSize, Locale locale = const Locale('ar')}) async {
    final router = await open(tester, ConsentRoutes.preview(id), size: size, locale: locale);
    await pumpUntil(tester, find.byKey(const Key('consent-present')));
    await tester.tap(find.byKey(const Key('consent-present')));
    await pumpUntil(tester, find.byKey(const Key('signatory-start')));
    // The page transition finishes: only patient mode is left.
    await tester.pump(const Duration(milliseconds: 600));
    await tester.scrollUntilVisible(
      find.byKey(const Key('signatory-start')),
      200,
      scrollable: find.descendant(of: find.byKey(const Key('signatory-form')), matching: find.byType(Scrollable)).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('signatory-start')));
    await pumpUntil(tester, find.byKey(const Key('reading-continue')));
    return router;
  }

  bool enabled(WidgetTester tester, String key) {
    final w = tester.widget(find.byKey(Key(key)));
    return switch (w) {
      ButtonStyleButton() => w.onPressed != null,
      CheckboxListTile() => w.onChanged != null,
      _ => throw StateError('not a button: $w'),
    };
  }

  Future<void> readToEnd(WidgetTester tester) async {
    expect(enabled(tester, 'reading-continue'), isFalse, reason: 'locked until the text was scrolled to the end');
    for (var i = 0; i < 40 && !enabled(tester, 'reading-continue'); i++) {
      await tester.drag(find.byKey(const Key('consent-document')), const Offset(0, -1500));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('reading-end')), findsOneWidget);
    expect(enabled(tester, 'reading-continue'), isTrue);
    await tester.tap(find.byKey(const Key('reading-continue')));
    await pumpUntil(tester, find.byKey(const Key('signature-pad')));
  }

  Future<void> signAndAccept(WidgetTester tester) async {
    await drawSignature(tester);
    await tester.ensureVisible(find.byKey(const Key('signature-confirm')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signature-confirm')));
    await settleReal(tester);
    await pumpUntil(tester, find.byKey(const Key('signature-accepted')));
  }

  group('fake back end follows §11', () {
    test('present needs a preview of the current revision, then moves to awaiting_patient_review', () async {
      await expectLater(signing.present('cs-1', const SignatoryInput.patient()), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'preview_required')));
      await consents.preview('cs-1');
      final presented = await signing.present('cs-1', const SignatoryInput.patient());
      expect(presented.session.status, ConsentStatus.awaitingPatientReview);
      expect(status('cs-1'), ConsentStatus.awaitingPatientReview);
      expect(DocumentHash.ofJson(presented.documentJson), DocumentHash.of(consents.record('cs-1').document));
      // Not a draft any more: presenting again is an invalid transition.
      await expectLater(
        signing.present('cs-1', const SignatoryInput.patient()),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'invalid_transition').having((e) => e.details['from'], 'from', 'awaiting_patient_review')),
      );
    });

    test('review-complete refuses another hash (document_changed) and a stale revision (revision_conflict)', () async {
      await consents.preview('cs-1');
      final p = await signing.present('cs-1', const SignatoryInput.patient());
      await expectLater(
        signing.reviewComplete('cs-1', revisionNo: 1, documentSha256: '0' * 64),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'document_changed')),
      );
      final sha = DocumentHash.ofJson(p.documentJson);
      await expectLater(
        signing.reviewComplete('cs-1', revisionNo: 9, documentSha256: sha),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'revision_conflict').having((e) => e.details['current_revision_no'], 'current', 1)),
      );
      final s = await signing.reviewComplete('cs-1', revisionNo: 1, documentSha256: sha);
      expect(s.status, ConsentStatus.awaitingSignature);
      expect(s.reviewCompletedAt, isNotNull);
      // No signature yet: confirm is refused.
      await expectLater(
        signing.confirm('cs-1', revisionNo: 1, documentSha256: sha),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'signature_required')),
      );
      // Send-back only from awaiting_doctor_finalization.
      await expectLater(signing.sendBack('cs-1'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'invalid_transition')));
    });

    test('a signature outside awaiting_signature is invalid_state; an employee cannot send back (doctor_required)', () async {
      await consents.preview('cs-1');
      await signing.present('cs-1', const SignatoryInput.patient());
      await expectLater(
        signing.uploadSignature('cs-1', png: Uint8List(8), revisionNo: 1),
        throwsA(isA<ApiError>().having((e) => e.code, 'code', 'invalid_state').having((e) => e.details['status'], 'status', 'awaiting_patient_review')),
      );
      final staff = FakeSigningRepository(consents: consents, latencyMs: 0, isDoctor: () => false);
      await expectLater(staff.sendBack('cs-1'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'doctor_required')));
    });

    test('the image rules: not a PNG, too small an image, white and blank are refused', () async {
      expect(FakeSigningRepository.checkSignatureImage(Uint8List.fromList([1, 2, 3])), 'bad_image');
      final short = img.Image(width: 1600, height: 200)..clear(img.ColorRgb8(255, 255, 255));
      expect(FakeSigningRepository.checkSignatureImage(Uint8List.fromList(img.encodePng(short))), 'bad_image', reason: 'under 300 px high');
      final white = img.Image(width: 1600, height: 800)..clear(img.ColorRgb8(255, 255, 255));
      expect(FakeSigningRepository.checkSignatureImage(Uint8List.fromList(img.encodePng(white))), 'blank');
      final dark = img.Image(width: 1600, height: 800)..clear(img.ColorRgb8(0, 0, 0));
      expect(FakeSigningRepository.checkSignatureImage(Uint8List.fromList(img.encodePng(dark))), 'bad_image', reason: 'not on white');
    });

    test('a minor needs the guardian (never a representative) with name, relation and a valid ID; the ID comes back as its last four digits', () async {
      final c = await consents.create(
        const NewConsent(
          patientId: 'p-minor',
          procedures: [NewConsentProcedure(procedureId: 'pr-ENDO-RCT')],
          isMinor: true,
        ),
        idempotencyKey: 'k-minor',
      );
      await consents.preview(c.id);
      Future<void> refused(SignatoryInput s, String field, String code) =>
          expectLater(signing.present(c.id, s), throwsA(isA<ApiError>().having((e) => (e.details['codes'] as Map)[field], field, [code])));
      await refused(const SignatoryInput.patient(), 'signatory.role', 'guardian_required');
      await refused(const SignatoryInput(role: SignatoryRole.patient, fullName: 'مريض'), 'signatory.full_name', 'prohibited');
      await refused(const SignatoryInput(role: SignatoryRole.guardian, relation: 'الأب', idNumber: '1000000001'), 'signatory.full_name', 'required');
      await refused(
        const SignatoryInput(role: SignatoryRole.guardian, fullName: 'سعد', relation: 'الأب', idNumber: '3000'),
        'signatory.id_number',
        'invalid_format',
      );
      await refused(
        const SignatoryInput(role: SignatoryRole.representative, fullName: 'ممثل تجريبي', relation: 'وكيل', idNumber: '2000000019'),
        'signatory.role',
        'guardian_required',
      );
      final p = await signing.present(
        c.id,
        const SignatoryInput(role: SignatoryRole.guardian, fullName: 'سعد التجريبي', relation: 'الأب', idNumber: '1000004417'),
      );
      expect(p.session.signatory.role, SignatoryRole.guardian);
      expect(p.session.signatory.idLast4, '4417');
    });

    test('decline only while the patient reads or signs, and deletes the signature', () async {
      await expectLater(signing.decline('cs-1'), throwsA(isA<ApiError>().having((e) => e.code, 'code', 'invalid_transition')));
      await consents.preview('cs-1');
      await signing.present('cs-1', const SignatoryInput.patient());
      await signing.decline('cs-1', reason: DeclineReason.notReady);
      expect(status('cs-1'), ConsentStatus.declined);
      expect(signing.calls.last, 'decline:not_ready');
    });
  });

  testWidgets('happy path: present, read to the end, sign, tick, confirm; hand back; the doctor reviews and sends back', (tester) async {
    final router = await startAsPatient(tester);
    expect(status('cs-1'), ConsentStatus.awaitingPatientReview);
    expect(signing.calls, ['present']);
    // The patient sees the masked identity, the doctor and the clinic; no editing badges.
    expect(find.byKey(const Key('consent-header-patient')), findsOneWidget);
    expect(find.textContaining('•••• 8123'), findsOneWidget);
    expect(find.text('د. اختبار'), findsOneWidget);
    expect(find.byKey(const Key('consent-policy-additionOnly')), findsNothing);
    // Locked: the back arrow is gone, the staff exit is there.
    expect(find.byKey(const Key('patient-mode-cancel')), findsNothing);
    expect(find.byKey(const Key('patient-mode-exit')), findsOneWidget);

    await readToEnd(tester);
    expect(signing.calls, ['present', 'review-complete']);
    expect(status('cs-1'), ConsentStatus.awaitingSignature);

    expect(enabled(tester, 'signing-confirm'), isFalse);
    await signAndAccept(tester);
    expect(signing.calls.last, 'signature');
    await tester.ensureVisible(find.byKey(const Key('signing-agree')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signing-agree')));
    await tester.pump();
    expect(enabled(tester, 'signing-confirm'), isTrue);
    await tester.tap(find.byKey(const Key('signing-confirm')));
    await pumpUntil(tester, find.byKey(const Key('patient-handback')));
    expect(status('cs-1'), ConsentStatus.awaitingDoctorFinalization);
    expect(signing.calls.last, 'confirm');
    expect(find.text('شكراً لك'), findsOneWidget);

    // Behind the staff lock to the doctor's review.
    await tester.tap(find.byKey(const Key('handback-continue')));
    await pumpUntil(tester, find.byKey(const Key('review-signature-image')));
    expect(verifier.asked, 1);
    expect(router.routerDelegate.currentConfiguration.uri.path, ConsentRoutes.review('cs-1'));
    expect(find.byKey(const Key('review-revision')), findsOneWidget);
    expect(find.byKey(const Key('consent-status-awaiting_doctor_finalization')), findsOneWidget);
    expect(tester.widget<ButtonStyleButton>(find.byKey(const Key('review-finalise'))).onPressed, isNotNull, reason: 'final approval is live (§12.1)');
    expect(find.byKey(const Key('review-hint')), findsOneWidget);

    await tester.tap(find.byKey(const Key('review-send-back')));
    await pumpUntil(tester, find.byKey(const Key('send-back-confirm')));
    await tester.tap(find.byKey(const Key('send-back-confirm')));
    await pumpUntil(tester, find.byKey(const Key('consent-detail-preview')));
    expect(status('cs-1'), ConsentStatus.draft);
    expect(signing.calls.last, 'send-back');
    await expectLater(signing.evidence('cs-1'), throwsA(isA<ApiError>()), reason: 'the signature is gone');
  });

  testWidgets('the app in English: the signatory reads, signs and declines in Arabic only; the doctor\'s review keeps both languages', (tester) async {
    final ar = lookupAppLocalizations(const Locale('ar'));
    final en = lookupAppLocalizations(const Locale('en'));
    final document = consents.record('cs-1').document;
    // Plain English words from the blocks (markup and placeholders left out), and the header's English.
    final englishWords = [
      for (final b in document.blocks)
        if (RegExp(r'[A-Za-z]{4,}(?: [A-Za-z]{2,}){2}').firstMatch(b.bodyEn) case final m?) m.group(0)!,
    ];
    expect(englishWords, isNotEmpty);
    final englishHeader = [document.header.titleEn, for (final p in document.header.procedures) p.nameEn];

    // A tablet in portrait: on a phone the clinic's English review screen has its own layout limits.
    await startAsPatient(tester, locale: const Locale('en'), size: const Size(820, 1180));
    expect(find.text(ar.signPatientModeTitle), findsOneWidget);
    expect(find.text(ar.signReadingIntro), findsOneWidget);
    expect(find.text(en.signReadingIntro), findsNothing);
    expect(find.text(ar.signDecline), findsOneWidget);
    expect(
      tester.widget<Directionality>(find.ancestor(of: find.byKey(const Key('reading-banner')), matching: find.byType(Directionality)).first).textDirection,
      TextDirection.rtl,
    );
    for (final t in englishHeader) {
      expect(find.textContaining(t, findRichText: true), findsNothing, reason: '«$t» is English');
    }

    // The whole text, scrolled to the end: never an English body.
    for (var i = 0; i < 40 && find.byKey(const Key('reading-end')).evaluate().isEmpty; i++) {
      expect(find.byKey(const Key('consent-body-en')), findsNothing);
      for (final w in englishWords) {
        expect(find.textContaining(w, findRichText: true), findsNothing, reason: '«$w» is English');
      }
      await tester.drag(find.byKey(const Key('consent-document')), const Offset(0, -500));
      await tester.pump(const Duration(milliseconds: 100));
    }
    expect(find.byKey(const Key('consent-body-ar')), findsWidgets);
    await pumpUntil(tester, find.text(ar.signReadingContinue));
    await tester.tap(find.byKey(const Key('reading-continue')));
    await pumpUntil(tester, find.byKey(const Key('signature-pad')));

    // Signing: the summary in Arabic, the button without «Confirm Consent».
    final summary = find.byKey(const Key('signing-summary'));
    expect(find.descendant(of: summary, matching: find.text(document.header.titleAr)), findsOneWidget);
    expect(find.descendant(of: summary, matching: find.text('عيادة الاختبار')), findsOneWidget);
    expect(find.text('Test Clinic'), findsNothing);
    expect(find.text(ar.signConfirmConsent), findsOneWidget);
    expect(find.textContaining('Confirm'), findsNothing);
    expect(find.text(ar.signAgreeLabel), findsOneWidget);

    // The decline dialog, above the page, is Arabic too.
    await tester.tap(find.byKey(const Key('patient-decline')));
    await pumpUntil(tester, find.byKey(const Key('decline-dialog')));
    expect(find.text(ar.signDeclineTitle), findsOneWidget);
    expect(find.text(en.signDeclineTitle), findsNothing);
    await tester.tap(find.text(ar.signBack));
    await tester.pumpAndSettle();

    await signAndAccept(tester);
    await tester.ensureVisible(find.byKey(const Key('signing-agree')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signing-agree')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signing-confirm')));
    await pumpUntil(tester, find.byKey(const Key('patient-handback')));
    expect(find.text(ar.signHandBackTitle), findsOneWidget);
    expect(signing.calls, ['present', 'review-complete', 'signature', 'confirm'], reason: 'the same calls and hash as before');

    // The doctor's review is the clinic's screen: the app's language, both languages of the text.
    await tester.tap(find.byKey(const Key('handback-continue')));
    await pumpUntil(tester, find.byKey(const Key('review-signature-image')));
    final block = find.byKey(const Key('consent-block-p1.s1'));
    await tester.scrollUntilVisible(
      block,
      400,
      scrollable: find.descendant(of: find.byKey(const Key('consent-document')), matching: find.byType(Scrollable)).first,
    );
    expect(find.descendant(of: block, matching: find.byKey(const Key('consent-body-en'))), findsOneWidget);
    expect(find.textContaining(document.header.titleEn, findRichText: true), findsWidgets);
  });

  testWidgets('decline while reading, with a reason; the hand-back goes to the record behind the lock', (tester) async {
    final router = await startAsPatient(tester);
    await tester.tap(find.byKey(const Key('patient-decline')));
    await pumpUntil(tester, find.byKey(const Key('decline-dialog')));
    await tester.tap(find.byKey(const Key('decline-reason-wants_time')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('decline-submit')));
    await pumpUntil(tester, find.byKey(const Key('patient-declined')));
    expect(status('cs-1'), ConsentStatus.declined);
    expect(signing.calls.last, 'decline:wants_time');

    verifier.allow = false;
    await tester.tap(find.byKey(const Key('handback-continue')));
    await tester.pump();
    expect(find.byKey(const Key('patient-declined')), findsOneWidget, reason: 'a wrong unlock stays in patient mode');
    verifier.allow = true;
    await tester.tap(find.byKey(const Key('handback-continue')));
    await pumpUntil(tester, find.byKey(const Key('consent-detail')));
    expect(router.routerDelegate.currentConfiguration.uri.path, ConsentRoutes.detail('cs-1'));
  });

  testWidgets('a blank signature is refused on the device and never uploaded', (tester) async {
    await startAsPatient(tester);
    await readToEnd(tester);
    await tester.ensureVisible(find.byKey(const Key('signature-confirm')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signature-confirm')));
    await tester.pump();
    expect(find.byKey(const Key('signature-problem')), findsOneWidget);
    expect(find.text('لم يُرسم توقيع بعد.'), findsOneWidget);
    // A short tick is refused too.
    await drawSignature(tester, from: 0.45, span: 0.06);
    await tester.ensureVisible(find.byKey(const Key('signature-confirm')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signature-confirm')));
    await tester.pump();
    expect(find.byKey(const Key('signature-problem')), findsOneWidget);
    expect(signing.calls, isNot(contains('signature')));
    expect(find.byKey(const Key('signature-accepted')), findsNothing);
  });

  testWidgets('the box starts unticked and is gated by the accepted signature; redraw unticks it', (tester) async {
    await startAsPatient(tester);
    await readToEnd(tester);
    await tester.ensureVisible(find.byKey(const Key('signing-agree')));
    await tester.pump();
    expect(tester.widget<CheckboxListTile>(find.byKey(const Key('signing-agree'))).value, isFalse);
    expect(enabled(tester, 'signing-agree'), isFalse);
    expect(enabled(tester, 'signing-confirm'), isFalse);

    await tester.ensureVisible(find.byKey(const Key('signature-pad')));
    await tester.pump();
    await signAndAccept(tester);
    expect(enabled(tester, 'signing-agree'), isTrue);
    expect(enabled(tester, 'signing-confirm'), isFalse, reason: 'still unticked');
    await tester.ensureVisible(find.byKey(const Key('signing-agree')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signing-agree')));
    await tester.pump();
    expect(enabled(tester, 'signing-confirm'), isTrue);

    await tester.ensureVisible(find.byKey(const Key('signature-redraw')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signature-redraw')));
    await tester.pump();
    expect(tester.widget<CheckboxListTile>(find.byKey(const Key('signing-agree'))).value, isFalse);
    expect(enabled(tester, 'signing-agree'), isFalse);
    expect(enabled(tester, 'signing-confirm'), isFalse);
    expect(signing.calls, isNot(contains('confirm')));
  });

  testWidgets('a minor: the patient cannot sign; the guardian signs with name, relation and ID', (tester) async {
    final c = await consents.create(
      const NewConsent(
        patientId: 'p-minor',
        procedures: [NewConsentProcedure(procedureId: 'pr-ENDO-RCT')],
        isMinor: true,
      ),
      idempotencyKey: 'k-minor',
    );
    await consents.preview(c.id);
    await open(tester, SigningRoutes.patientMode(c.id));
    await pumpUntil(tester, find.byKey(const Key('signatory-minor-note')));
    await tester.pump(const Duration(milliseconds: 600));
    // Neither the patient nor a representative can be chosen; the guardian is preselected.
    await tester.tap(find.byKey(const Key('signatory-role-patient')));
    await tester.pump();
    expect(find.byKey(const Key('signatory-name')), findsOneWidget, reason: 'still the guardian');
    await tester.tap(find.byKey(const Key('signatory-role-representative')), warnIfMissed: false);
    await tester.pump();

    await tester.scrollUntilVisible(
      find.byKey(const Key('signatory-start')),
      200,
      scrollable: find.descendant(of: find.byKey(const Key('signatory-form')), matching: find.byType(Scrollable)).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('signatory-start')));
    await tester.pump();
    expect(find.text('هذا الحقل مطلوب.', skipOffstage: false), findsNWidgets(3));
    expect(signing.calls, isEmpty);

    await tester.enterText(find.byKey(const Key('signatory-name')), 'سعد مريض تجريبي');
    await tester.enterText(find.byKey(const Key('signatory-relation')), 'الأب');
    await tester.enterText(find.byKey(const Key('signatory-id')), '12345');
    await tester.scrollUntilVisible(
      find.byKey(const Key('signatory-start')),
      200,
      scrollable: find.descendant(of: find.byKey(const Key('signatory-form')), matching: find.byType(Scrollable)).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('signatory-start')));
    await tester.pump();
    expect(find.text('أدخل 10 أرقام تبدأ بالرقم 1 أو 2.'), findsOneWidget);
    await tester.enterText(find.byKey(const Key('signatory-id')), '1000004417');
    await tester.scrollUntilVisible(
      find.byKey(const Key('signatory-start')),
      200,
      scrollable: find.descendant(of: find.byKey(const Key('signatory-form')), matching: find.byType(Scrollable)).first,
    );
    await tester.pump();
    await tester.tap(find.byKey(const Key('signatory-start')));
    await pumpUntil(tester, find.byKey(const Key('reading-continue')));
    expect(signing.calls, ['present']);
    expect(signing.lastSignatory?.role, SignatoryRole.guardian, reason: 'the representative tile is disabled for a minor');
    await readToEnd(tester);
    expect(find.byKey(const Key('signing-summary-signatory')), findsOneWidget);
    expect(find.textContaining('•••• 4417'), findsWidgets);
  });

  testWidgets('a stale revision stops the session: the device goes back to staff', (tester) async {
    await startAsPatient(tester);
    await readToEnd(tester);
    await signAndAccept(tester);
    await tester.ensureVisible(find.byKey(const Key('signing-agree')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signing-agree')));
    await tester.pump();
    // The text changes on another device (a customisation) after it was shown.
    consents.bumpRevision('cs-1');
    await tester.tap(find.byKey(const Key('signing-confirm')));
    await pumpUntil(tester, find.byKey(const Key('patient-interrupted')));
    expect(find.text('تغيّر نص الإقرار بعد عرضه على المريض. يجب عرض النسخة الحالية من جديد.'), findsOneWidget);
    expect(status('cs-1'), ConsentStatus.awaitingSignature, reason: 'not confirmed');
  });

  testWidgets('a signature the server refuses is shown with its reason; the next drawing goes through', (tester) async {
    signing = _RefusingOnce(consents: consents);
    await startAsPatient(tester);
    await readToEnd(tester);
    await drawSignature(tester);
    await tester.ensureVisible(find.byKey(const Key('signature-confirm')));
    await tester.pump();
    await tester.tap(find.byKey(const Key('signature-confirm')));
    await settleReal(tester);
    await pumpUntil(tester, find.byKey(const Key('patient-mode-error')));
    expect(find.text('التوقيع صغير جداً أو قليل الحبر. أعد الرسم بحجم أكبر.'), findsOneWidget);
    expect(find.byKey(const Key('signature-accepted')), findsNothing);
    await tester.tap(find.byKey(const Key('signature-clear')));
    await tester.pump();
    await signAndAccept(tester);
    expect(find.byKey(const Key('patient-mode-error')), findsNothing);
  });

  testWidgets('leaving patient mode needs the staff lock; before handing over, cancel is free', (tester) async {
    final router = await open(tester, ConsentRoutes.preview('cs-1'));
    await pumpUntil(tester, find.byKey(const Key('consent-present')));
    await tester.tap(find.byKey(const Key('consent-present')));
    await pumpUntil(tester, find.byKey(const Key('patient-mode-cancel')));
    await tester.pump(const Duration(milliseconds: 600));
    await tester.tap(find.byKey(const Key('patient-mode-cancel')));
    await pumpUntil(tester, find.byKey(const Key('consent-present')));
    await tester.pump(const Duration(milliseconds: 600));
    expect(verifier.asked, 0);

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
    verifier.allow = false;
    await tester.tap(find.byKey(const Key('patient-mode-exit')));
    await tester.pump();
    expect(find.byKey(const Key('reading-continue')), findsOneWidget);
    // The system back is swallowed too.
    await tester.binding.handlePopRoute();
    await tester.pump();
    expect(find.byKey(const Key('reading-continue')), findsOneWidget);
    expect(verifier.asked, 2);
    verifier.allow = true;
    await tester.tap(find.byKey(const Key('patient-mode-exit')));
    await pumpUntil(tester, find.byKey(const Key('consent-detail')));
    expect(router.routerDelegate.currentConfiguration.uri.path, ConsentRoutes.detail('cs-1'));
  });

  testWidgets('iPad landscape: the text on one side, the pad on the other', (tester) async {
    await startAsPatient(tester, size: const Size(1180, 820));
    await readToEnd(tester);
    expect(find.byKey(const Key('signing-wide')), findsOneWidget);
    final pad = tester.getRect(find.byKey(const Key('signature-pad')));
    final text = tester.getRect(find.byKey(const Key('consent-document')));
    expect(pad.width, greaterThanOrEqualTo(400));
    expect(text.width, greaterThan(600));
    // Arabic: the document starts on the right, the panel is on the left.
    expect(pad.center.dx, lessThan(text.center.dx));
  });
}

/// Refuses the first upload as the server would (`signature_invalid`, `too_small`).
class _RefusingOnce extends FakeSigningRepository {
  _RefusingOnce({required super.consents}) : super(latencyMs: 0);

  bool _refused = false;

  @override
  Future<SigningSession> uploadSignature(String consentId, {required Uint8List png, required int revisionNo}) async {
    if (!_refused) {
      _refused = true;
      throw FakeSigningRepository.signatureInvalid('too_small');
    }
    return super.uploadSignature(consentId, png: png, revisionNo: revisionNo);
  }
}
