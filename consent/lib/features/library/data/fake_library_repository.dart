import 'package:dl_core/api/api_error.dart';
import 'package:dl_core/fake/fake_latency.dart';

import '../domain/library_models.dart';
import 'fake_library_data.dart';

/// Fake mode (`MOCK_DATA`): the catalogue of plan Appendix B and five sample templates (fake_library_data.dart),
/// served like docs/dental-consent-api.md §5. Like a demo clinic, it shows drafts, flagged.
class FakeLibraryRepository implements LibraryRepository {
  const FakeLibraryRepository({this.latencyMs = 300});

  final int latencyMs;

  Future<void> _delay() => latencyMs == 0 ? Future.value() : fakeLatency(latencyMs);

  @override
  Future<List<Specialty>> specialties() async {
    await _delay();
    return [for (final (i, (id, code, ar, en)) in fakeSpecialties.indexed) Specialty(id: id, code: code, nameAr: ar, nameEn: en, ordinal: i + 1)];
  }

  @override
  Future<List<Procedure>> procedures(String specialtyId) async {
    await _delay();
    return [
      for (final (id, sp, code, ar, en, la, xray, template) in fakeProcedures)
        if (sp == specialtyId)
          Procedure(id: id, specialtyId: sp, code: code, nameAr: ar, nameEn: en, localAnaesthesiaDefault: la, radiographyDefault: xray, templateId: template),
    ];
  }

  @override
  Future<List<TemplateSummary>> templates({String? kind, String? specialtyId, String? q}) async {
    await _delay();
    final query = q?.trim().toLowerCase() ?? '';
    return [
      for (final t in fakeTemplates)
        if ((kind == null || t.$3 == kind) &&
            (specialtyId == null || t.$4 == specialtyId) &&
            (query.isEmpty || t.$2.toLowerCase().contains(query) || t.$6.contains(query) || t.$7.toLowerCase().contains(query)))
          _summary(t),
    ];
  }

  @override
  Future<TemplateDetail> template(String id) async {
    await _delay();
    final t = fakeTemplates.where((t) => t.$1 == id).firstOrNull;
    if (t == null) throw const ApiError('not_found', 'غير موجود.', status: 404);
    return TemplateDetail(
      summary: _summary(t),
      version: TemplateVersion(
        id: '${t.$1}-v${t.$8}',
        versionNo: t.$8,
        status: t.$9 ? 'draft' : 'published',
        layout: 'standard',
        approvedOn: t.$10,
        sections: [
          for (final (i, (type, condition, policy, mandatory, review, dedupe, ar, en)) in t.$11.indexed)
            TemplateSection(
              id: '${t.$1}-s${i + 1}',
              ordinal: i + 1,
              sectionType: type,
              condition: SectionCondition.parse(condition),
              dedupeKey: dedupe,
              bodyAr: ar,
              bodyEn: en,
              editPolicy: EditPolicy.parse(policy),
              mandatory: mandatory,
              reviewOnChange: review,
            ),
        ],
      ),
    );
  }

  static TemplateSummary _summary(FakeTemplate t) => TemplateSummary(
    id: t.$1,
    code: t.$2,
    kind: t.$3,
    specialtyId: t.$4,
    procedureId: t.$5,
    titleAr: t.$6,
    titleEn: t.$7,
    currentVersionNo: t.$8,
    isDraft: t.$9,
  );
}
