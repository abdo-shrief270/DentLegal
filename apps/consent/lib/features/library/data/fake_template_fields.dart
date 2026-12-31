import '../domain/library_models.dart';
import 'fake_library_data.dart';

/// Fake mode (`MOCK_DATA`): the form fields (`@field`) of the demo templates, by template id, written by hand because
/// fake_library_data.dart is generated. They mirror the client's forms in
/// apps/api/database/seeders/consent-templates/library (extraction and implant forms, and the general dental
/// photography consent). Synthetic.
const fakeTemplateFields = <String, List<TemplateField>>{
  'tp-DEMO-GEN-PHOTOGRAPHY': [
    TemplateField(
      key: 'uses',
      type: TemplateFieldType.checkboxes,
      labelAr: 'الاستخدامات المسموح بها',
      labelEn: 'Permitted uses',
      isRequired: true,
      options: [
        FieldOption(key: 'record', labelAr: 'الملف الطبي والعلاج فقط', labelEn: 'Medical record and treatment only'),
        FieldOption(key: 'lab', labelAr: 'التواصل مع المختبر أو الأخصائيين', labelEn: 'Communication with the lab or specialists'),
        FieldOption(key: 'education', labelAr: 'التعليم والمؤتمرات دون إظهار الهوية', labelEn: 'Education and conferences without identification'),
        FieldOption(key: 'social', labelAr: 'النشر في وسائل التواصل والموقع دون إظهار الوجه', labelEn: 'Social media and website without showing the face'),
        FieldOption(key: 'face', labelAr: 'النشر مع إظهار الوجه', labelEn: 'Publication showing the face'),
      ],
    ),
  ],
  'tp-DEMO-GEN-EXTRACTION': [
    TemplateField(
      key: 'procedure_type',
      type: TemplateFieldType.choice,
      labelAr: 'نوع الإجراء',
      labelEn: 'Procedure',
      allowsOther: true,
      options: [
        FieldOption(key: 'simple_extraction', labelAr: 'خلع سن بسيط', labelEn: 'Simple extraction'),
        FieldOption(key: 'surgical_extraction', labelAr: 'خلع جراحي / ضرس عقل مطمور', labelEn: 'Surgical extraction / impacted wisdom tooth'),
        FieldOption(key: 'root_removal', labelAr: 'استئصال جذر / جراحة سن', labelEn: 'Root removal / dental surgery'),
      ],
    ),
  ],
  'tp-DEMO-ENDO-RCT': [
    TemplateField(
      key: 'medical_history',
      type: TemplateFieldType.checkboxes,
      labelAr: 'التاريخ الطبي',
      labelEn: 'Medical History',
      allowsOther: true,
      options: [
        FieldOption(key: 'diabetes', labelAr: 'سكري', labelEn: 'Diabetes'),
        FieldOption(key: 'hypertension', labelAr: 'ضغط', labelEn: 'Hypertension'),
        FieldOption(key: 'anticoagulants', labelAr: 'مميعات دم', labelEn: 'Anticoagulants'),
        FieldOption(key: 'smoking', labelAr: 'تدخين', labelEn: 'Smoking'),
      ],
    ),
    TemplateField(key: 'canals', type: TemplateFieldType.text, labelAr: 'عدد القنوات المتوقع', labelEn: 'Expected number of canals'),
  ],
};

/// Fake mode: a general consent template (`kind=general`, chosen without procedures), written by hand like the fields
/// above because the generated demo data has none. Short synthetic wording after the library's photography consent.
const fakeGeneralTemplates = <FakeTemplate>[
  (
    'tp-DEMO-GEN-PHOTOGRAPHY',
    'DEMO-GEN-PHOTOGRAPHY',
    'general',
    null,
    null,
    'إقرار تصوير الأسنان (نموذج تجريبي)',
    'Dental photography consent (demo)',
    'side_by_side',
    [
      (
        'description',
        'always',
        'addition_only',
        true,
        false,
        null,
        '**مسودة تجريبية غير معتمدة.**\n\nتُلتقط صور سريرية للأسنان والفم لتوثيق الحالة ووضع خطة العلاج، وتُحفظ ضمن الملف الطبي.',
        '**Synthetic draft, not approved.**\n\nClinical photographs of the teeth and mouth are taken to document the condition and plan the treatment, and are kept in the medical record.',
      ),
      (
        'general',
        'always',
        'locked',
        true,
        false,
        null,
        'رفض الاستخدامات غير العلاجية لا يؤثر على العلاج، ويمكن سحب الموافقة عليها في أي وقت.',
        'Declining non-clinical uses does not affect treatment, and consent to them can be withdrawn at any time.',
      ),
      ('patient_ack', 'always', 'locked', true, false, null, 'أقرّ بأنني قرأت هذا الإقرار وفهمته.', 'I confirm that I have read and understood this consent.'),
    ],
  ),
];

/// The generated demo templates and the hand-written general ones.
const fakeAllTemplates = <FakeTemplate>[...fakeTemplates, ...fakeGeneralTemplates];
