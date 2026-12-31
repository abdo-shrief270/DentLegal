import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/fake/fake_latency.dart';

import '../domain/library_models.dart';
import 'fake_library_data.dart';
import 'fake_template_fields.dart';
import '../../../core/demo/store_screenshots.dart';

/// Fake mode (`MOCK_DATA`): the back end's catalogue and synthetic demo templates (fake_library_data.dart, generated
/// from apps/api/database/seeders), served like docs/dental-consent-api.md §5 to a demo clinic. As on the server, the
/// demo templates are drafts (version 1, `is_draft: true`); [published] lists codes to serve as published instead,
/// for the tests.
class FakeLibraryRepository implements LibraryRepository {
  const FakeLibraryRepository({this.latencyMs = 300, this.published = const {}});

  final int latencyMs;
  final Set<String> published;

  /// The approval date given to [published] templates.
  static const approvedOn = '2026-12-01';

  Future<void> _delay() => latencyMs == 0 ? Future.value() : fakeLatency(latencyMs);

  @override
  Future<List<Specialty>> specialties() async {
    await _delay();
    return [for (final (i, (id, code, ar, en)) in fakeSpecialties.indexed) Specialty(id: id, code: code, nameAr: ar, nameEn: en, ordinal: (i + 1) * 10)];
  }

  @override
  Future<List<Procedure>> procedures(String specialtyId) async {
    await _delay();
    return [
      for (final (id, sp, code, ar, en, la, xray, template) in fakeProcedures)
        if (sp == specialtyId)
          Procedure(
            id: id,
            specialtyId: sp,
            code: code,
            nameAr: ar,
            nameEn: en,
            localAnaesthesiaDefault: la,
            radiographyDefault: xray,
            templateId: template,
            fields: fakeTemplateFields[template] ?? const [],
          ),
    ]..sort((a, b) => a.code.compareTo(b.code));
  }

  @override
  Future<List<TemplateSummary>> templates({String? kind, String? specialtyId, String? q}) async {
    await _delay();
    final query = q?.trim().toLowerCase() ?? '';
    return [
      for (final t in fakeAllTemplates)
        if ((kind == null || t.$3 == kind) &&
            (specialtyId == null || t.$4 == specialtyId) &&
            (query.isEmpty || t.$2.toLowerCase().contains(query) || t.$6.contains(query) || t.$7.toLowerCase().contains(query)))
          _summary(t),
    ]..sort((a, b) => a.code.compareTo(b.code));
  }

  @override
  Future<TemplateDetail> template(String id) async {
    await _delay();
    final t = fakeAllTemplates.where((t) => t.$1 == id).firstOrNull;
    if (t == null) throw const ApiError('not_found', 'العنصر المطلوب غير موجود.', status: 404);
    final isPublished = storeScreenshots || published.contains(t.$2);
    return TemplateDetail(
      summary: _summary(t),
      version: TemplateVersion(
        id: '${t.$1}-v1',
        versionNo: 1,
        status: isPublished ? 'published' : 'draft',
        layout: t.$8,
        approvedOn: isPublished ? approvedOn : null,
        sections: [
          for (final (i, (type, condition, policy, mandatory, review, dedupe, ar, en)) in t.$9.indexed)
            TemplateSection(
              id: '${t.$1}-s${i + 1}',
              ordinal: i + 1,
              sectionType: type,
              condition: SectionCondition.parse(condition),
              dedupeKey: dedupe,
              bodyAr: storeText(ar),
              bodyEn: storeText(en),
              editPolicy: EditPolicy.parse(policy),
              mandatory: mandatory,
              reviewOnChange: review,
            ),
        ],
        fields: fakeTemplateFields[t.$1] ?? const [],
      ),
    );
  }

  TemplateSummary _summary(FakeTemplate t) => TemplateSummary(
    id: t.$1,
    code: t.$2,
    kind: t.$3,
    specialtyId: t.$4,
    procedureId: t.$5,
    titleAr: storeText(t.$6),
    titleEn: storeText(t.$7),
    currentVersionNo: 1,
    isDraft: !storeScreenshots && !published.contains(t.$2),
    fields: fakeTemplateFields[t.$1] ?? const [],
  );
}
