import 'dart:convert';
import 'dart:io';

import 'package:dental_consent/features/consents/domain/consent_models.dart';
import 'package:dental_consent/features/patients/domain/patient.dart';
import 'package:dental_consent/features/signing/domain/document_hash.dart';
import 'package:flutter_test/flutter_test.dart';

/// `document_sha256` (contract §11): canonical JSON of the ConsentDocument (keys sorted, blocks in order, header
/// without the logo URL), SHA-256, lowercase hex. The expected value was computed independently with
/// `json.dumps(doc, sort_keys=True, separators=(',', ':'), ensure_ascii=False)` and SHA-256 (the same bytes as PHP's
/// `json_encode` with `JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES` over a key-sorted array).
void main() {
  Map<String, Object?> vector() => jsonDecode('''
{
  "consent_id": "cs-1", "number": "DC-2026-000101", "revision_no": 2, "layout": "side_by_side", "watermark": null,
  "header": {
    "clinic": {"name_ar": "عيادة الاختبار", "name_en": "Test Clinic", "logo": {"url": "https://example.test/logo.png?sig=abc", "height_mm": 18}},
    "doctor": {"name": "د. اختبار", "licence_no": null},
    "patient": {"full_name": "مريض تجريبي", "national_id_last4": "1234", "medical_file_no": "F-1/2"},
    "date": "2026-12-20", "title_ar": "إقرار موافقة مستنيرة", "title_en": "Informed consent",
    "procedures": [{"name_ar": "علاج العصب", "name_en": "Root canal", "placeholders": {"tooth": "36", "area": null}}]
  },
  "blocks": [
    {"key": "p1.s1", "group": "procedure", "procedure_index": 1, "section_type": "risks", "condition": "always", "dedupe_key": null,
     "edit_policy": "locked", "mandatory": true, "review_on_change": false,
     "body_ar": "قد يحدث **ألم** خفيف.\\n- تورم", "body_en": "Mild \\"pain\\" may occur.",
     "source": {"template_id": "t1", "version_id": "v1", "section_id": "s1"}},
    {"key": "g.s2", "group": "general", "procedure_index": null, "section_type": "patient_ack", "condition": "always", "dedupe_key": "ack",
     "edit_policy": "addition_only", "mandatory": true, "review_on_change": true,
     "body_ar": "أقر بأنني قرأت.", "body_en": "I confirm I have read.",
     "source": {"template_id": "t1", "version_id": "v1", "section_id": "s9"}}
  ]
}''') as Map<String, Object?>;

  const expected = 'faf4f45729b9dfd2a6323d5a9727454a734a5e0bb23f3e465be7175e226ea767';

  test('matches the fixed vector', () {
    expect(DocumentHash.ofJson(vector()), expected);
  });

  test('canonical text: sorted keys, no whitespace, Unicode and slashes unescaped, no logo URL', () {
    final text = DocumentHash.canonical(vector());
    expect(text, startsWith('{"blocks":[{"body_ar":"قد يحدث **ألم** خفيف.\\n- تورم","body_en":"Mild \\"pain\\" may occur.","condition":"always"'));
    expect(text, contains('"logo":{"height_mm":18}'));
    expect(text, contains('"medical_file_no":"F-1/2"'));
    expect(text, isNot(contains('example.test')));
    expect(text, isNot(contains(' :')));
  });

  test('key order and the signed logo link do not matter; block order and text do', () {
    final reordered = vector();
    final header = reordered.remove('header');
    reordered['header'] = header;
    ((((reordered['header'] as Map)['clinic'] as Map)['logo']) as Map)['url'] = 'https://example.test/logo.png?sig=OTHER';
    expect(DocumentHash.ofJson(reordered), expected);

    final swapped = vector();
    swapped['blocks'] = (swapped['blocks'] as List).reversed.toList();
    expect(DocumentHash.ofJson(swapped), isNot(expected));

    final edited = vector();
    ((edited['blocks'] as List).first as Map)['body_en'] = 'Mild pain may occur.';
    expect(DocumentHash.ofJson(edited), isNot(expected));
  });

  test('matches the vector produced by the back end (Records/DocumentHash.php): empty {} and [], U+2028, control characters, header.patient of §9.5', () {
    // test/fixtures/document_hash_vector.json hashed by the PHP class; the canonical text is its output, byte for byte.
    final json = jsonDecode(File('test/fixtures/document_hash_vector.json').readAsStringSync()) as Map<String, Object?>;
    final canonical = File('test/fixtures/document_hash_vector.canonical.txt').readAsStringSync();
    expect(DocumentHash.canonical(json), canonical);
    expect(DocumentHash.ofJson(json), '29f553d96ac397626512d5ccbb84f92b2732077bda84626f7f009e36a8a8b9fa');
  });

  test('header.patient.sex and header.department: read from the server\'s JSON and written back the same', () {
    final json = jsonDecode(File('test/fixtures/document_hash_vector.json').readAsStringSync()) as Map<String, Object?>;
    json.remove('extra');
    final header = json['header'] as Map<String, Object?>;
    header['parent'] = null;
    (header['patient'] as Map<String, Object?>)['sex'] = 'female';
    header['department'] = 'قسم التقويم';
    for (final p in header['procedures'] as List) {
      (p as Map<String, Object?>).putIfAbsent('fields', () => <Object?>[]);
    }
    header['fields'] = <Object?>[];
    final model = ConsentDocument.fromJson(json.cast<String, dynamic>());
    expect(model.header.patientSex, PatientSex.female);
    expect(model.header.department, 'قسم التقويم');
    expect(DocumentHash.documentJson(model), json);
    expect(DocumentHash.of(model), DocumentHash.ofJson(json));
  });

  test("the contract's example", () {
    expect(DocumentHash.canonical(jsonDecode(r'{"c":[],"b":{},"a":"x/y\n"}') as Map<String, Object?>), r'{"a":"x/y\n","b":{},"c":[]}');
  });

  test('the fake builds the same JSON from the app model as the server sends: both sides hash alike', () {
    final json = jsonDecode(File('test/fixtures/document_hash_vector.json').readAsStringSync()) as Map<String, Object?>;
    json.remove('extra');
    // Since §12.3 every document carries `header.parent` (null unless a withdrawal or addendum); the fixture predates it.
    (json['header'] as Map<String, Object?>).putIfAbsent('parent', () => null);
    // Likewise `header.patient.sex` and `header.department` (the paper form's «الجنس» and «القسم / الوحدة»).
    ((json['header'] as Map<String, Object?>)['patient'] as Map<String, Object?>).putIfAbsent('sex', () => null);
    (json['header'] as Map<String, Object?>).putIfAbsent('department', () => null);
    // Likewise every procedure carries its resolved template fields (`[]` without any).
    for (final p in (json['header'] as Map<String, Object?>)['procedures'] as List) {
      (p as Map<String, Object?>).putIfAbsent('fields', () => <Object?>[]);
    }
    // And `header.fields`, a general consent's own template fields (`[]` on other records).
    (json['header'] as Map<String, Object?>).putIfAbsent('fields', () => <Object?>[]);
    final model = ConsentDocument.fromJson(json.cast<String, dynamic>());
    expect(DocumentHash.documentJson(model), json);
    expect(DocumentHash.of(model), DocumentHash.ofJson(json));

    // A procedure's fields round-trip exactly: every option with `checked`, the Other text, the text value.
    final procedures = (json['header'] as Map<String, Object?>)['procedures'] as List;
    (procedures.first as Map<String, Object?>)['fields'] = [
      {
        'key': 'medical_history',
        'type': 'checkboxes',
        'label_ar': 'التاريخ الطبي',
        'label_en': 'Medical History',
        'options': [
          {'key': 'diabetes', 'label_ar': 'سكري', 'label_en': 'Diabetes', 'checked': true},
          {'key': 'smoking', 'label_ar': 'تدخين', 'label_en': 'Smoking', 'checked': false},
        ],
        'other': 'ربو',
        'text': null,
      },
      {'key': 'canals', 'type': 'text', 'label_ar': 'عدد القنوات', 'label_en': 'Canals', 'options': <Object?>[], 'other': null, 'text': '3'},
    ];
    final withFields = ConsentDocument.fromJson(json.cast<String, dynamic>());
    expect(withFields.header.procedures.first.fields.first.options.first.checked, isTrue);
    expect(DocumentHash.documentJson(withFields), json);
    expect(DocumentHash.of(withFields), DocumentHash.ofJson(json));
  });

  test("a general consent's header.fields round-trip; a document from before them still reads and hashes as sent", () {
    final json = jsonDecode(File('test/fixtures/document_hash_vector.json').readAsStringSync()) as Map<String, Object?>;
    json.remove('extra');
    final header = json['header'] as Map<String, Object?>;
    header
      ..putIfAbsent('parent', () => null)
      ..putIfAbsent('department', () => null)
      ..['procedures'] = <Object?>[]
      ..['title_ar'] = 'إقرار تصوير الأسنان'
      ..['title_en'] = 'Dental photography consent';
    (header['patient'] as Map<String, Object?>).putIfAbsent('sex', () => null);

    // Older: no `header.fields` at all. The app hashes the server's JSON as it is, and the model reads no fields.
    final older = ConsentDocument.fromJson(json.cast<String, dynamic>());
    expect(older.header.fields, isEmpty);
    final olderHash = DocumentHash.ofJson(json);
    expect(DocumentHash.canonical(json), isNot(contains('"fields"')));

    header['fields'] = [
      {
        'key': 'uses',
        'type': 'checkboxes',
        'label_ar': 'الاستخدامات المسموح بها',
        'label_en': 'Permitted uses',
        'options': [
          {'key': 'record', 'label_ar': 'الملف الطبي فقط', 'label_en': 'Medical record only', 'checked': true},
          {'key': 'face', 'label_ar': 'النشر مع إظهار الوجه', 'label_en': 'Publication showing the face', 'checked': false},
        ],
        'other': null,
        'text': null,
      },
      {'key': 'note', 'type': 'text', 'label_ar': 'ملاحظة', 'label_en': 'Note', 'options': <Object?>[], 'other': null, 'text': 'Case 12-B'},
    ];
    final model = ConsentDocument.fromJson(json.cast<String, dynamic>());
    expect(model.header.fields.map((f) => f.key), ['uses', 'note']);
    expect(model.header.fields.first.options.map((o) => o.checked), [true, false]);
    expect(model.header.fields.last.text, 'Case 12-B');
    expect(DocumentHash.documentJson(model), json);
    expect(DocumentHash.of(model), DocumentHash.ofJson(json));
    expect(DocumentHash.ofJson(json), isNot(olderHash));
  });
}
