import 'package:dl_core/api/api_error.dart';

import '../../customize/domain/change_rules.dart';
import '../../customize/domain/customization_models.dart';
import '../../customize/domain/word_diff.dart';
import '../../library/data/fake_library_data.dart';
import '../../library/data/fake_template_fields.dart';
import '../../library/domain/library_models.dart';
import '../domain/consent_models.dart';
import '../../../core/demo/store_screenshots.dart';

/// What the fake composer produced for one record: the blocks (no header), whether any came from an unpublished
/// version, the procedures with the template version behind each, and a general consent's template with its fields.
class FakeComposition {
  const FakeComposition({required this.blocks, required this.usesDraft, required this.procedures, this.generalTemplate});

  final List<ConsentBlock> blocks;
  final bool usesDraft;
  final List<ConsentProcedure> procedures;

  /// A general consent's template, its fields included (null for other kinds).
  final TemplateSummary? generalTemplate;
}

/// A local stand-in for the server's composer (docs/dental-consent-api.md §8, plan §6.3), over the fake library data
/// generated from the back end's demo templates. It follows the same rules, so the demo matches the server:
///
/// 1. each procedure's template, in the doctor's order, whole (a procedure without a template is a 422
///    `template_not_published` with `details.procedure_id`);
/// 2. sections whose condition (`local_anaesthesia`, `radiography`, `minor`) is false are dropped;
/// 3. the general LA module once if LA is planned, the general radiography module once if imaging is;
/// 4. sections with the same `dedupe_key` are one statement: the first wins, in procedure order;
/// 5. order: procedure blocks, LA module, radiography module, general blocks, then questions, acknowledgements and
///    the guardian block (only for a minor);
/// 6. the GA record comes from the `ga` template alone.
///
/// Keys and details follow the contract's "details settled while building": `p<n>.s<ordinal>` for anything from
/// procedure n (its general and closing sections keep it, with `group: general`), `m.la.s<ordinal>` /
/// `m.rad.s<ordinal>`, `g.s<ordinal>` for the record's own general or GA template.
///
/// The demo templates are drafts (as on a demo clinic), which sets the draft watermark; [published] lists template
/// codes to treat as published instead, for the tests. [policies] changes a section's edit policy and mandatory flag,
/// keyed `<template code>#<ordinal>`, for the tests of policies the demo templates don't use.
class FakeComposer {
  const FakeComposer({this.published = const {}, this.policies = const {}});

  final Set<String> published;
  final Map<String, (EditPolicy, bool)> policies;

  static const laModuleCode = 'MOD-LA-GENERAL';
  static const radModuleCode = 'MOD-RAD-GENERAL';

  /// A treatment consent ([procedures], 1–10) or a general consent ([generalTemplateId], a `kind=general` template).
  FakeComposition compose(NewConsent input) {
    if (input.gaPlanned && input.kind != ConsentKind.treatment) throw validation('ga_planned', 'prohibited');
    final general = <_Pending>[];
    final body = <ConsentBlock>[];
    final seen = <String>{};
    final procedures = <ConsentProcedure>[];
    TemplateSummary? generalTemplate;
    var usesDraft = false;
    // Blocks from a module or the record's own template take the placeholders of the only procedure, if one.
    final shared = input.kind == ConsentKind.treatment && input.procedures.length == 1 ? input.procedures.single.placeholders : const ProcedurePlaceholders();

    bool keep(FakeSection s) {
      if (s.$1 == 'guardian' && !input.isMinor) return false;
      return switch (SectionCondition.parse(s.$2)) {
        SectionCondition.localAnaesthesia => input.localAnaesthesia,
        SectionCondition.radiography => input.radiography,
        SectionCondition.minor => input.isMinor,
        _ => true,
      };
    }

    void addGeneral(_Pending pending) {
      final dedupe = pending.section.$6;
      if (dedupe != null && !seen.add(dedupe)) return;
      general.add(pending);
    }

    if (input.kind == ConsentKind.general) {
      final t = fakeAllTemplates.where((t) => t.$1 == input.generalTemplateId && t.$3 == 'general').firstOrNull;
      if (t == null) throw validation('general_template_id', 'template_not_selectable');
      usesDraft |= _isDraft(t);
      // The answers to the general template's own fields, as the server checks them (`fields.<key>`).
      final fields = fakeTemplateFields[t.$1] ?? const <TemplateField>[];
      _checkAnswers(fields, input.fields, 'fields');
      generalTemplate = TemplateSummary(
        id: t.$1,
        code: t.$2,
        kind: t.$3,
        titleAr: t.$6,
        titleEn: t.$7,
        currentVersionNo: 1,
        isDraft: _isDraft(t),
        fields: fields,
      );
      for (final (i, s) in t.$9.indexed) {
        if (!keep(s)) continue;
        if (_isGeneral(s)) {
          addGeneral(_Pending(t, i + 1, s, shared, 'g.s${i + 1}', null));
        } else {
          body.add(_block(t, i + 1, s, shared, key: 'g.s${i + 1}', group: BlockGroup.general));
        }
      }
    } else {
      if (input.procedures.isEmpty || input.procedures.length > 10) throw validation('procedures', input.procedures.isEmpty ? 'required' : 'max');
      for (final (n, chosen) in input.procedures.indexed) {
        final p = fakeProcedures.where((p) => p.$1 == chosen.procedureId).firstOrNull;
        if (p == null) throw validation('procedures.$n.procedure_id', 'procedure_not_selectable');
        final t = fakeAllTemplates.where((t) => t.$1 == p.$8).firstOrNull;
        if (t == null) {
          throw ApiError('template_not_published', 'لا يوجد نموذج معتمد لهذا الإجراء.', status: 422, details: {'procedure_id': p.$1});
        }
        final draft = _isDraft(t);
        usesDraft |= draft;
        // The answers to the template's fields: known keys only, required ones present (as the server checks).
        final fields = fakeTemplateFields[t.$1] ?? const <TemplateField>[];
        _checkAnswers(fields, chosen.fields, 'procedures.$n.fields');
        procedures.add(
          ConsentProcedure(
            procedureId: p.$1,
            code: p.$3,
            nameAr: p.$4,
            nameEn: p.$5,
            templateId: t.$1,
            templateVersionId: '${t.$1}-v1',
            versionNo: 1,
            isDraft: draft,
            placeholders: chosen.placeholders,
            fields: chosen.fields,
            templateFields: fields,
          ),
        );
        for (final (i, s) in t.$9.indexed) {
          if (!keep(s)) continue;
          final key = 'p${n + 1}.s${i + 1}';
          if (_isGeneral(s)) {
            // Keeps its procedure's key, in the general part.
            addGeneral(_Pending(t, i + 1, s, chosen.placeholders, key, n + 1));
          } else {
            body.add(_block(t, i + 1, s, chosen.placeholders, key: key, group: BlockGroup.procedure, procedureIndex: n + 1));
          }
        }
      }
    }

    final modules = <ConsentBlock>[];
    for (final (wanted, code, prefix) in [(input.localAnaesthesia, laModuleCode, 'm.la'), (input.radiography, radModuleCode, 'm.rad')]) {
      if (!wanted) continue;
      final t = fakeModuleTemplates.where((t) => t.$2 == code).firstOrNull;
      if (t == null) throw ApiError('template_not_published', 'لا يوجد نموذج معتمد لهذه الوحدة.', status: 422, details: {'template_code': code});
      usesDraft |= _isDraft(t);
      for (final (i, s) in t.$9.indexed) {
        if (s.$6 != null && !seen.add(s.$6!)) continue;
        modules.add(_block(t, i + 1, s, shared, key: '$prefix.s${i + 1}', group: BlockGroup.module));
      }
    }

    return FakeComposition(blocks: [...body, ...modules, ..._ordered(general)], usesDraft: usesDraft, procedures: procedures, generalTemplate: generalTemplate);
  }

  /// Known keys only, required ones present: 422 on `<path>.<key>`, as the server checks.
  static void _checkAnswers(List<TemplateField> fields, Map<String, Object?> answers, String path) {
    for (final key in answers.keys) {
      if (!fields.any((f) => f.key == key)) throw validation('$path.$key', 'unknown_field');
    }
    for (final f in fields) {
      if (f.isRequired && answers[f.key] == null) throw validation('$path.${f.key}', 'field_required');
    }
  }

  /// The linked GA record (rule 6): for each procedure's specialty in order, a `ga` template of that specialty, then
  /// the general GA templates (no specialty) by code. No modules and no treatment section; the placeholders of the
  /// only procedure, if one.
  FakeComposition composeGa(NewConsent input) {
    final specialties = [for (final chosen in input.procedures) ?fakeProcedures.where((p) => p.$1 == chosen.procedureId).firstOrNull?.$2];
    final generalGa = fakeAllTemplates.where((t) => t.$3 == 'ga' && t.$4 == null).toList()..sort((a, b) => a.$2.compareTo(b.$2));
    final t = [for (final sp in specialties) ...fakeAllTemplates.where((t) => t.$3 == 'ga' && t.$4 == sp), ...generalGa].firstOrNull;
    if (t == null) throw const ApiError('template_not_published', 'لا يوجد نموذج معتمد للتخدير العام.', status: 422, details: {'template_kind': 'ga'});
    final shared = input.procedures.length == 1 ? input.procedures.single.placeholders : const ProcedurePlaceholders();
    final general = <_Pending>[];
    final body = <ConsentBlock>[];
    final seen = <String>{};
    for (final (i, s) in t.$9.indexed) {
      final condition = SectionCondition.parse(s.$2);
      if ((condition == SectionCondition.minor || s.$1 == 'guardian') && !input.isMinor) continue;
      // The GA record never carries LA or radiography content.
      if (condition == SectionCondition.localAnaesthesia || condition == SectionCondition.radiography) continue;
      if (_isGeneral(s)) {
        if (s.$6 != null && !seen.add(s.$6!)) continue;
        general.add(_Pending(t, i + 1, s, shared, 'g.s${i + 1}', null));
      } else {
        body.add(_block(t, i + 1, s, shared, key: 'g.s${i + 1}', group: BlockGroup.general));
      }
    }
    return FakeComposition(blocks: [...body, ..._ordered(general)], usesDraft: _isDraft(t), procedures: const []);
  }

  bool _isDraft(FakeTemplate t) => !storeScreenshots && !published.contains(t.$2);

  /// General statements (a `dedupe_key`, or `section_type = general`) and the closing blocks leave their procedure.
  static bool _isGeneral(FakeSection s) => s.$6 != null || s.$1 == 'general' || ConsentBlock.closingTypes.contains(s.$1);

  /// General blocks in the order met, then the closing ones by type (questions, patient, doctor, guardian).
  List<ConsentBlock> _ordered(List<_Pending> general) {
    final statements = general.where((g) => !ConsentBlock.closingTypes.contains(g.section.$1)).toList();
    final closing = [for (final type in ConsentBlock.closingTypes) ...general.where((g) => g.section.$1 == type)];
    return [
      for (final g in [...statements, ...closing])
        _block(g.template, g.ordinal, g.section, g.values, key: g.key, group: BlockGroup.general, procedureIndex: g.procedureIndex),
    ];
  }

  ConsentBlock _block(
    FakeTemplate t,
    int ordinal,
    FakeSection s,
    ProcedurePlaceholders values, {
    required String key,
    required BlockGroup group,
    int? procedureIndex,
  }) {
    final (type, condition, policyCode, mandatoryFlag, review, dedupe, ar, en) = s;
    final (policy, mandatory) = policies['${t.$2}#$ordinal'] ?? (EditPolicy.parse(policyCode), mandatoryFlag);
    return ConsentBlock(
      key: key,
      group: group,
      procedureIndex: procedureIndex,
      sectionType: type,
      condition: SectionCondition.parse(condition),
      dedupeKey: dedupe,
      editPolicy: policy,
      mandatory: mandatory,
      reviewOnChange: review,
      bodyAr: fillPlaceholders(storeText(ar), values),
      bodyEn: fillPlaceholders(storeText(en), values),
      source: BlockSource(templateId: t.$1, versionId: '${t.$1}-v1', sectionId: '${t.$1}-s$ordinal'),
    );
  }

  /// Customisation (§10): [changes] applied to a revision's [blocks] in [mode] as the server does, all or nothing,
  /// with each block's edit policy enforced (`block_not_found`, `block_locked`, `advanced_mode_required`,
  /// `addition_only`, `block_mandatory`, `reason_required`, `text_too_long`, `no_change`). New additions blocks are
  /// keyed from `x<firstAdditionNo>`.
  ChangeApplication customize(List<ConsentBlock> blocks, List<ContentChange> changes, {required int firstAdditionNo, required CustomizationMode mode}) =>
      ChangeRules.apply(blocks, changes, mode: mode, firstAdditionNo: firstAdditionNo);

  /// The word-level diff of two revisions, per block and language.
  List<BlockDiff> diff(List<ConsentBlock> from, List<ConsentBlock> to) => diffBlocks(from, to);

  /// `{{tooth}}` and `{{area}}` replaced by their values; an unfilled one stays as it is.
  static String fillPlaceholders(String text, ProcedurePlaceholders values) {
    var out = text;
    if (values.tooth case final tooth?) out = out.replaceAll('{{tooth}}', tooth);
    if (values.area case final area?) out = out.replaceAll('{{area}}', area);
    return out;
  }

  /// A 422 `validation_failed` as the server sends it: Arabic messages in `fields`, codes in `codes`.
  static ApiError validation(String field, String code) => ApiError(
    'validation_failed',
    'البيانات المدخلة غير صحيحة.',
    status: 422,
    details: {
      'fields': {
        field: ['قيمة غير مقبولة.'],
      },
      'codes': {
        field: [code],
      },
    },
  );
}

class _Pending {
  const _Pending(this.template, this.ordinal, this.section, this.values, this.key, this.procedureIndex);

  final FakeTemplate template;
  final int ordinal;
  final FakeSection section;
  final ProcedurePlaceholders values;
  final String key;
  final int? procedureIndex;
}
