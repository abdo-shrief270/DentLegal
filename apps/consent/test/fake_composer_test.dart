import 'package:dental_consent/features/consents/data/fake_composer.dart';
import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/library/domain/library_models.dart';
import 'package:dl_core/api/api_error.dart';
import 'package:flutter_test/flutter_test.dart';

/// The fake composer against the contract's composer rules (docs/dental-consent-api.md §8, plan §6.3), over the
/// demo templates, so the demo matches the server.
void main() {
  const composer = FakeComposer();
  const rct = NewConsentProcedure(
    procedureId: 'pr-ENDO-RCT',
    placeholders: ProcedurePlaceholders(tooth: '36'),
  );
  const extraction = NewConsentProcedure(procedureId: 'pr-GEN-EXTRACTION');

  NewConsent treatment(List<NewConsentProcedure> procedures, {bool la = false, bool rad = false, bool minor = false, bool ga = false}) =>
      NewConsent(patientId: 'p-1', procedures: procedures, localAnaesthesia: la, radiography: rad, isMinor: minor, gaPlanned: ga);

  List<String> keys(FakeComposition c) => [for (final b in c.blocks) b.key];

  test('procedures in order and whole, then the LA module, the radiography module, then general statements', () {
    final c = composer.compose(treatment([rct, extraction], la: true, rad: true));
    expect(keys(c), [for (var s = 1; s <= 8; s++) 'p1.s$s', for (var s = 1; s <= 5; s++) 'p2.s$s', 'm.la.s1', 'm.la.s2', 'm.rad.s1', 'm.rad.s2', 'p1.s9']);
    expect(c.blocks.where((b) => b.group == BlockGroup.procedure).map((b) => b.procedureIndex).toSet(), {1, 2});
    expect(c.blocks.where((b) => b.key.startsWith('m.')).every((b) => b.group == BlockGroup.module), isTrue);
    // The closing acknowledgement keeps its procedure's key, in the general part.
    expect(c.blocks.last.group, BlockGroup.general);
    expect(c.blocks.last.sectionType, 'patient_ack');
  });

  test('the doctor\'s order decides: reversing the procedures reverses their blocks', () {
    final c = composer.compose(treatment([extraction, rct]));
    expect(c.blocks.first.source.templateId, 'tp-DEMO-GEN-EXTRACTION');
    expect(c.procedures.map((p) => p.procedureId), ['pr-GEN-EXTRACTION', 'pr-ENDO-RCT']);
    // First occurrence of the shared acknowledgement wins, in procedure order: the extraction's.
    expect(c.blocks.where((b) => b.dedupeKey == 'general.patient_ack').single.key, 'p1.s6');
  });

  test('conditional sections are dropped when the answer is no, and no module is added', () {
    final c = composer.compose(treatment([rct, extraction]));
    expect(c.blocks.where((b) => b.condition != SectionCondition.always), isEmpty);
    expect(c.blocks.where((b) => b.group == BlockGroup.module), isEmpty);
    expect(keys(c), isNot(contains('p1.s7')));
  });

  test('the LA module comes once however many procedures need it; procedure-specific LA notes stay under their procedure', () {
    final c = composer.compose(treatment([rct, extraction], la: true));
    expect(c.blocks.where((b) => b.key.startsWith('m.la')), hasLength(2));
    expect(c.blocks.where((b) => b.key.startsWith('m.rad')), isEmpty);
    final notes = c.blocks.where((b) => b.group == BlockGroup.procedure && b.condition == SectionCondition.localAnaesthesia);
    expect(notes.map((b) => b.procedureIndex), [1, 2]);
  });

  test('dedupe_key: one statement per key, never by text similarity', () {
    final c = composer.compose(treatment([rct, extraction, const NewConsentProcedure(procedureId: 'pr-PERIO-DEEP-CLEANING')]));
    expect(c.blocks.where((b) => b.sectionType == 'patient_ack'), hasLength(1));
    // Each procedure keeps its own risks, even where they read alike.
    expect(c.blocks.where((b) => b.sectionType == 'risks'), hasLength(3));
  });

  test('placeholders are filled per procedure; an unfilled one stays as {{tooth}}', () {
    final c = composer.compose(treatment([rct, extraction], rad: true));
    expect(c.blocks.firstWhere((b) => b.key == 'p1.s1').bodyEn, contains('tooth 36'));
    expect(c.blocks.firstWhere((b) => b.key == 'p1.s8').bodyAr, contains('للسن 36'));
    expect(c.blocks.firstWhere((b) => b.key == 'p2.s1').bodyEn, contains('{{tooth}}'));
    expect(c.procedures.first.placeholders.tooth, '36');
  });

  test('demo templates are drafts (the draft watermark); published versions are not', () {
    expect(composer.compose(treatment([rct])).usesDraft, isTrue);
    const published = FakeComposer(published: {'DEMO-ENDO-RCT', 'MOD-LA-GENERAL'});
    expect(published.compose(treatment([rct], la: true)).usesDraft, isFalse);
    expect(published.compose(treatment([rct], la: true, rad: true)).usesDraft, isTrue, reason: 'the radiography module is still a draft');
  });

  test('a procedure without a template: 422 template_not_published naming the procedure', () {
    expect(
      () => composer.compose(treatment([rct, const NewConsentProcedure(procedureId: 'pr-GEN-COMPOSITE')])),
      throwsA(
        isA<ApiError>().having((e) => e.code, 'code', 'template_not_published').having((e) => e.details['procedure_id'], 'procedure', 'pr-GEN-COMPOSITE'),
      ),
    );
  });

  test('validation codes: an unknown procedure, no procedures, a GA plan on a general consent, an unknown general form', () {
    Matcher code(String field, String c) => throwsA(
      isA<ApiError>().having((e) => e.code, 'code', 'validation_failed').having((e) => e.details['codes'], 'codes', {
        field: [c],
      }),
    );
    expect(
      () => composer.compose(treatment([const NewConsentProcedure(procedureId: 'pr-NOPE')])),
      code('procedures.0.procedure_id', 'procedure_not_selectable'),
    );
    expect(() => composer.compose(treatment([])), code('procedures', 'required'));
    expect(
      () => composer.compose(const NewConsent(patientId: 'p-1', kind: ConsentKind.general, generalTemplateId: 'x', gaPlanned: true)),
      code('ga_planned', 'prohibited'),
    );
    expect(
      () => composer.compose(const NewConsent(patientId: 'p-1', kind: ConsentKind.general, generalTemplateId: 'x')),
      code('general_template_id', 'template_not_selectable'),
    );
  });

  test('the GA record: the ga template alone, keys g.s<n>, the guardian only for a minor, never LA or radiography', () {
    final adult = composer.composeGa(treatment([rct], la: true, rad: true, ga: true));
    expect(adult.blocks.map((b) => b.key), ['g.s1', 'g.s2', 'g.s3', 'g.s5']);
    expect(adult.blocks.every((b) => b.source.templateId == 'tp-DEMO-GA'), isTrue);
    expect(adult.blocks.where((b) => b.group == BlockGroup.module || b.sectionType == 'local_anaesthesia'), isEmpty);
    expect(adult.procedures, isEmpty);

    final minor = composer.composeGa(treatment([rct], ga: true, minor: true));
    expect(minor.blocks.map((b) => b.sectionType).toList().sublist(3), ['patient_ack', 'guardian'], reason: 'closing order: patient, then guardian');
  });

  test('guardian sections need is_minor whatever their condition', () {
    final c = composer.compose(treatment([rct], minor: false));
    expect(c.blocks.where((b) => b.sectionType == 'guardian'), isEmpty);
  });
}
