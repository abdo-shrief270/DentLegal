import '../domain/library_models.dart';

/// Fake mode (`MOCK_DATA`): the form fields (`@field`) of the demo templates, by template id, written by hand because
/// fake_library_data.dart is generated. They mirror the client's forms in
/// backend/database/seeders/consent-templates/library (extraction and implant forms). Synthetic.
const fakeTemplateFields = <String, List<TemplateField>>{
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
