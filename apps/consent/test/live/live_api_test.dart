@Tags(['live'])
library;

import 'dart:io';
import 'dart:math';
import 'dart:typed_data';

import 'package:dental_consent/features/auth/data/http_auth_repository.dart';
import 'package:dental_consent/features/clinics/data/dc_api.dart';
import 'package:dental_consent/features/clinics/data/http_clinic_repository.dart';
import 'package:dental_consent/features/clinics/domain/clinic_models.dart';
import 'package:dental_consent/features/consents/data/http_consent_repository.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/customize/data/http_customization_repository.dart';
import 'package:dental_consent/features/entitlement/data/http_entitlement_repository.dart';
import 'package:dental_consent/features/library/data/http_library_repository.dart';
import 'package:dental_consent/features/lifecycle/domain/lifecycle_models.dart';
import 'package:dental_consent/features/ocr/domain/ocr_models.dart';
import 'package:dental_consent/features/lifecycle/data/http_lifecycle_repository.dart';
import 'package:dental_consent/features/ocr/data/http_ocr_repository.dart';
import 'package:dental_consent/features/patients/data/http_patient_repository.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/signing/data/http_signing_repository.dart';
import 'package:dental_consent/features/signing/domain/document_hash.dart';
import 'package:dental_consent/features/signing/domain/signing_models.dart';
import 'package:dental_consent/features/staff/data/http_staff_activation_repository.dart';
import 'package:dio/dio.dart';
import 'package:dl_core/api/api_client.dart';
import 'package:dl_core/api/token_store.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:image/image.dart' as img;

/// The app's real HTTP repositories against a running API, not the fakes: every answer must parse into the app's
/// models with the values the screens show. Run against a local back end with synthetic data only, never production:
///
///     LIVE_API=http://127.0.0.1:8088 LIVE_LOGIN=0500000999 LIVE_PASSWORD=… flutter test test/live --tags live
///
/// The account must be an active dentist who owns a demo clinic (tools/demo/review_demo.py sets that up).
void main() {
  final env = Platform.environment;
  final base = env['LIVE_API'];
  final skip = base == null ? 'set LIVE_API, LIVE_LOGIN and LIVE_PASSWORD to run against a live API' : null;

  late MemoryTokenStore tokens;
  late ApiClient api;
  ScopeHeaders? scope;

  setUpAll(() {
    tokens = MemoryTokenStore();
    api = ApiClient(tokens: tokens, baseUrl: base)..installClinicScope(() => scope);
    final keysOut = env['LIVE_KEYS_OUT'];
    if (keysOut != null) api.dio.interceptors.add(_KeyRecorder(File(keysOut)));
  });

  test(
    'sign in, entitlement, clinic, library, patients, OCR, consent, signing, finalisation, lifecycle, staff',
    () async {
      // Auth and entitlement.
      final auth = HttpAuthRepository(api, tokens, platform: 'android');
      final session = await auth.login(env['LIVE_LOGIN']!, env['LIVE_PASSWORD']!);
      expect(session.profile?.name, isNotEmpty, reason: 'session name');
      expect((await auth.restore())?.profile?.name, session.profile?.name, reason: '/dc/me');
      final entitlement = await HttpEntitlementRepository(api).check();
      expect(entitlement.entitled, isTrue, reason: '/dc/entitlement');

      // Clinic context and management.
      final clinics = HttpClinicRepository(api);
      final ctx = await clinics.context();
      final clinic = ctx.clinics.map((a) => a.clinic).firstWhere((c) => c.isDemo, orElse: () => fail('no demo clinic in /dc/me/context'));
      expect(clinic.nameAr, isNotEmpty);
      scope = ScopeHeaders(clinicId: clinic.id);
      expect((await clinics.clinic(clinic.id)).id, clinic.id);
      final members = await clinics.members(clinic.id);
      expect(members, isNotEmpty, reason: 'members');
      expect(members.first.name, isNotEmpty, reason: 'member name');
      await clinics.grants(clinic.id);
      await clinics.branding(clinic.id);
      final updated = await clinics.updateClinic(clinic.id, ClinicDraft.of(clinic));
      expect(updated.nameAr, clinic.nameAr, reason: 'PATCH clinic');

      // Library.
      final library = HttpLibraryRepository(api);
      final specialties = await library.specialties();
      expect(specialties, isNotEmpty, reason: 'specialties');
      final templates = await library.templates(kind: 'procedure');
      expect(templates, isNotEmpty, reason: 'templates (demo clinic sees drafts)');
      final template = await library.template(templates.first.id);
      expect(template.version.sections, isNotEmpty, reason: 'template sections');
      final procedures = await library.procedures(templates.first.specialtyId!);
      final procedure = procedures.firstWhere((p) => p.templateId != null, orElse: () => fail('no procedure with a template'));

      // Patients.
      final patients = HttpPatientRepository(api);
      final suffix = (DateTime.now().millisecondsSinceEpoch % 900 + 100).toString();
      final newPatient = NewPatient(fullName: 'مريض اختبار الربط', nationalId: '1000001$suffix', mobile: '0500001$suffix', age: 40, fileNo: 'LIVE-$suffix');
      await patients.match(newPatient);
      final patient = await patients.create(newPatient);
      expect(patient.fullName, 'مريض اختبار الربط');
      expect((await patients.get(patient.id)).fullName, patient.fullName, reason: 'GET patient');
      expect(await patients.search('مريض اختبار'), isNotEmpty, reason: 'name search');
      expect(await patients.search('0500001$suffix'), isNotEmpty, reason: 'mobile search');

      // OCR: a synthetic exam sheet, kept with the patient.
      final ocr = HttpOcrRepository(api);
      final sheet = File('../../tools/demo/samples/exam-sheet-1.png').readAsBytesSync();
      var job = await ocr.submit(Uint8List.fromList(sheet));
      for (var i = 0; i < 60 && !{'completed', 'failed', 'expired'}.contains(job.status.name); i++) {
        await Future<void>.delayed(const Duration(seconds: 1));
        job = await ocr.get(job.id);
      }
      expect(job.status.name, 'completed', reason: 'OCR job');
      expect(job.fields?[OcrField.fullName]?.value, isNotNull, reason: 'OCR full name');
      await ocr.confirm(job.id, patientId: patient.id, correctedFields: const []);
      expect(await patients.examSheets(patient.id), isNotEmpty, reason: 'exam sheets');

      // Consent: create, preview, customisation history.
      final consents = HttpConsentRepository(api);
      final created = await consents.create(
        NewConsent(
          patientId: patient.id,
          procedures: [
            NewConsentProcedure(
              procedureId: procedure.id,
              placeholders: const ProcedurePlaceholders(tooth: '36', area: 'الفك السفلي'),
            ),
          ],
          localAnaesthesia: true,
          idDocumentChecked: true,
        ),
        idempotencyKey: 'live-$suffix-${DateTime.now().microsecondsSinceEpoch}',
      );
      expect(created.id, isNotEmpty);
      final preview = await consents.preview(created.id);
      expect(preview.blocks, isNotEmpty, reason: 'preview blocks');
      final customize = HttpCustomizationRepository(api);
      expect(await customize.revisions(created.id), isNotEmpty, reason: 'customisation revisions');

      // Signing session and finalisation, with the hash the app computes.
      final signing = HttpSigningRepository(api);
      final presented = await signing.present(created.id, const SignatoryInput.patient());
      final hash = DocumentHash.ofJson(presented.documentJson);
      final revision = presented.session.revisionNo;
      await signing.reviewComplete(created.id, revisionNo: revision, documentSha256: hash);
      await signing.uploadSignature(created.id, png: _signature(), revisionNo: revision);
      await signing.confirm(created.id, revisionNo: revision, documentSha256: hash);
      final evidence = await signing.evidence(created.id);
      expect(evidence, isNotNull);
      await signing.verifyPassword(env['LIVE_PASSWORD']!);
      final signed = await signing.finalize(
        created.id,
        revisionNo: revision,
        documentSha256: hash,
        idempotencyKey: 'fin-$suffix-${DateTime.now().microsecondsSinceEpoch}',
      );
      expect(signed.summary.status.name, 'signed', reason: 'finalised status');

      // Lists, lifecycle and the PDF.
      final page = await consents.list(const ConsentQuery());
      expect(page.items.map((c) => c.id), contains(created.id), reason: 'consent list');
      expect(await consents.patientConsents(patient.id), isNotEmpty, reason: 'patient consents');
      expect((await consents.get(created.id)).summary.status.name, 'signed');
      final lifecycle = HttpLifecycleRepository(api);
      expect((await lifecycle.document(created.id)).blocks, isNotEmpty, reason: 'document');
      final files = await lifecycle.files(created.id);
      final pdf = files.firstWhere((f) => f.kind == ConsentFileKind.finalPdf, orElse: () => fail('no pdf in files: ${files.map((f) => f.kind)}'));
      expect(await lifecycle.download(pdf), isNotEmpty, reason: 'PDF download');
      await lifecycle.verification(created.id);
      final withdrawal = await lifecycle.withdrawal(created.id, reason: 'اختبار الربط');
      expect(withdrawal.id, isNot(created.id), reason: 'withdrawal record');

      // Staff: invite an employee and activate them with the access code.
      final invite = await clinics.inviteStaff(clinic.id, name: 'موظف اختبار الربط', phone: '0500002$suffix');
      expect(invite.code.code, isNotEmpty, reason: 'access code');
      final staffTokens = MemoryTokenStore();
      final staffApi = ApiClient(tokens: staffTokens, baseUrl: base);
      final staff = await HttpStaffActivationRepository(
        staffApi,
        staffTokens,
        platform: 'android',
      ).activate(phone: '0500002$suffix', accessCode: invite.code.code, password: 'Live-staff-2026');
      expect(staff.isStaff, isTrue, reason: 'staff session');

      await auth.logout();
      expect(await tokens.read(), isNull);
    },
    skip: skip,
    timeout: const Timeout(Duration(minutes: 5)),
  );
}

/// A synthetic signature, different on every run: the API refuses one it has seen before.
Uint8List _signature() {
  final rng = Random();
  final image = img.Image(width: 1600, height: 500)..clear(img.ColorRgb8(255, 255, 255));
  var x = 160, y = 250;
  for (var i = 0; i < 16; i++) {
    final nx = x + 70 + rng.nextInt(20), ny = 80 + rng.nextInt(340);
    img.drawLine(image, x1: x, y1: y, x2: nx, y2: ny, color: img.ColorRgb8(10, 10, 30), thickness: 6);
    x = nx;
    y = ny;
  }
  return img.encodePng(image);
}

/// With LIVE_KEYS_OUT set, writes every JSON key path the API answered with (`GET /dc/clinics/{id} data.name_ar`), to
/// compare with the keys the app's models read.
class _KeyRecorder extends Interceptor {
  _KeyRecorder(this.out);

  final File out;

  @override
  void onResponse(Response<dynamic> response, ResponseInterceptorHandler handler) {
    final route = '${response.requestOptions.method} ${response.requestOptions.path.replaceAll(RegExp('[0-9a-f]{8}-[0-9a-f-]{27}'), '{id}')}';
    final keys = <String>{};
    void walk(Object? v, String path) {
      if (v is Map) {
        v.forEach((k, child) => walk(child, path.isEmpty ? '$k' : '$path.$k'));
        if (v.isEmpty) keys.add(path);
      } else if (v is List) {
        for (final e in v) {
          walk(e, '$path[]');
        }
      } else {
        keys.add(path);
      }
    }

    walk(response.data, '');
    out.writeAsStringSync(keys.map((k) => '$route\t$k\n').join(), mode: FileMode.append);
    handler.next(response);
  }
}
