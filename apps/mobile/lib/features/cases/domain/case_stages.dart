import 'case_models.dart';

/// What a stage field holds: a date, one line, or a paragraph.
enum StageFieldKind { date, text, paragraph }

/// One detail a stage asks for, beyond the common three (body, reference, date). [key] is the wire key in
/// `stage_data`; the server has the same rules (backend StageData).
class StageField {
  const StageField(this.key, this.label, this.kind, {this.required = false, this.hint, this.maxLength, this.future = false});

  final String key;
  final String label;
  final StageFieldKind kind;
  final bool required;
  final String? hint;
  final int? maxLength;

  /// A date that may be ahead (a hearing, a session, a policy's end); other dates are on or before today.
  final bool future;
}

/// The stages' structure, mirrored from the backend (CaseStage, CaseStageGroup, StageData) so the wizard can show a
/// stage's form and checklist before the case exists.
extension CaseStageInfo on CaseStage {
  StageGroup get group => switch (this) {
    CaseStage.reportStatement || CaseStage.investigationStatement => StageGroup.statement,
    CaseStage.settlement => StageGroup.settlement,
    CaseStage.insuranceClaim => StageGroup.insurance,
    _ => StageGroup.court,
  };

  /// The settlement is guidance only: no data, documents, analysis or credits.
  bool get guidanceOnly => this == CaseStage.settlement;

  /// The stage answers a judgment or decision: its date and summary are required.
  bool get answersADecision => const {
    CaseStage.convictionAppeal,
    CaseStage.convictionSupremeCourt,
    CaseStage.violationObjection,
    CaseStage.disciplineAppeal,
    CaseStage.disciplineSupremeCourt,
  }.contains(this);

  /// Where the complaint usually goes from here (a suggestion, not a rule).
  List<CaseStage> get usualNext => switch (this) {
    CaseStage.reportStatement => const [CaseStage.investigationStatement, CaseStage.settlement, CaseStage.courtMemo],
    CaseStage.investigationStatement => const [CaseStage.settlement, CaseStage.courtMemo, CaseStage.violationObjection],
    CaseStage.settlement => const [CaseStage.courtMemo],
    CaseStage.courtMemo => const [CaseStage.convictionAppeal, CaseStage.violationObjection, CaseStage.insuranceClaim],
    CaseStage.convictionAppeal => const [CaseStage.convictionSupremeCourt, CaseStage.insuranceClaim],
    CaseStage.convictionSupremeCourt => const [CaseStage.insuranceClaim],
    CaseStage.violationObjection => const [CaseStage.disciplineAppeal],
    CaseStage.disciplineAppeal => const [CaseStage.disciplineSupremeCourt],
    CaseStage.disciplineSupremeCourt || CaseStage.insuranceClaim => const [],
  };

  /// The details only this stage asks for.
  List<StageField> get fields {
    if (answersADecision) {
      return const [
        StageField('judgment_date', 'تاريخ الحكم أو القرار', StageFieldKind.date, required: true),
        StageField('judgment_summary', 'ملخص الحكم أو القرار', StageFieldKind.paragraph, required: true, maxLength: 2000, hint: 'ما الذي قضى به باختصار'),
        StageField('objection_grounds', 'لماذا تعترض؟', StageFieldKind.paragraph, maxLength: 4000, hint: 'ما تراه خطأً في الحكم أو القرار (اختياري)'),
      ];
    }
    return switch (this) {
      CaseStage.investigationStatement => const [
        StageField('investigation_date', 'موعد التحقيق', StageFieldKind.date),
        StageField('investigator_questions', 'أسئلة المحقق', StageFieldKind.paragraph, maxLength: 4000, hint: 'سؤال في كل سطر، كما وردت (اختياري)'),
      ],
      CaseStage.settlement => const [StageField('session_date', 'موعد جلسة الصلح', StageFieldKind.date, future: true)],
      CaseStage.courtMemo => const [StageField('hearing_date', 'موعد الجلسة', StageFieldKind.date, future: true)],
      CaseStage.insuranceClaim => const [
        StageField('policy_valid_until', 'سريان الوثيقة حتى', StageFieldKind.date, future: true),
        StageField('claim_amount', 'مبلغ المطالبة', StageFieldKind.text, maxLength: 40, hint: 'مثال: 25,000 ريال'),
        StageField('claim_reason', 'سبب المطالبة', StageFieldKind.paragraph, maxLength: 2000, hint: 'الحكم أو القرار الذي ألزمك بالتعويض'),
      ],
      _ => const [],
    };
  }

  /// The documents this stage's file needs (the server returns the same list once the case exists).
  List<StageRequirement> get requirements {
    const record = StageRequirement(key: 'medical_record', label: 'السجل الطبي للمريض', required: true);
    const xrays = StageRequirement(key: 'radiographs', label: 'الأشعة والتقارير');
    return switch (this) {
      CaseStage.reportStatement => const [
        StageRequirement(key: 'complaint', label: 'صورة البلاغ أو الشكوى', required: true),
        record,
        xrays,
        StageRequirement(key: 'consent', label: 'نموذج الإقرار والموافقة'),
      ],
      CaseStage.investigationStatement => const [
        StageRequirement(key: 'summons', label: 'خطاب الاستدعاء أو أسئلة التحقيق', required: true),
        record,
        xrays,
        StageRequirement(key: 'previous_statement', label: 'الإفادة السابقة'),
      ],
      CaseStage.settlement => const [],
      CaseStage.courtMemo => const [
        StageRequirement(key: 'claim', label: 'صحيفة الدعوى أو خطاب الإحالة', required: true),
        record,
        StageRequirement(key: 'expert_report', label: 'تقرير اللجنة أو الخبير'),
        StageRequirement(key: 'previous_statement', label: 'الإفادات السابقة'),
      ],
      CaseStage.convictionAppeal || CaseStage.convictionSupremeCourt => const [
        StageRequirement(key: 'judgment', label: 'صورة الحكم المعترض عليه', required: true),
        StageRequirement(key: 'previous_memo', label: 'المذكرات السابقة'),
        record,
      ],
      CaseStage.violationObjection => const [
        StageRequirement(key: 'decision', label: 'قرار المخالفة', required: true),
        record,
        StageRequirement(key: 'previous_statement', label: 'الإفادات السابقة'),
      ],
      CaseStage.disciplineAppeal || CaseStage.disciplineSupremeCourt => const [
        StageRequirement(key: 'decision', label: 'القرار أو الحكم التأديبي', required: true),
        StageRequirement(key: 'previous_memo', label: 'التظلمات والمذكرات السابقة'),
        record,
      ],
      CaseStage.insuranceClaim => const [
        StageRequirement(key: 'policy', label: 'وثيقة التأمين', required: true),
        StageRequirement(key: 'judgment', label: 'الحكم أو القرار بالتعويض', required: true),
        StageRequirement(key: 'receipts', label: 'إيصالات السداد'),
      ],
    };
  }

  /// The date on the stage that the dentist should watch (a hearing, an investigation, a session).
  String? get keyDateField => switch (this) {
    CaseStage.investigationStatement => 'investigation_date',
    CaseStage.settlement => 'session_date',
    CaseStage.courtMemo => 'hearing_date',
    _ => null,
  };
}

extension StageGroupInfo on StageGroup {
  List<CaseStage> get stages => [
    for (final s in CaseStage.values)
      if (s.group == this) s,
  ];

  List<CaseOutcome> get outcomes => switch (this) {
    StageGroup.statement => const [CaseOutcome.dismissed],
    StageGroup.settlement => const [CaseOutcome.settled],
    StageGroup.court => const [CaseOutcome.acquitted, CaseOutcome.convicted],
    StageGroup.insurance => const [CaseOutcome.compensated],
  };
}

/// Which document kind (the server's) a checklist item is uploaded as.
DocumentKind documentKindFor(String requirementKey) => switch (requirementKey) {
  'complaint' || 'summons' || 'claim' => DocumentKind.complaintLetter,
  'medical_record' => DocumentKind.medicalRecord,
  'radiographs' => DocumentKind.radiology,
  'consent' => DocumentKind.consentForm,
  'policy' || 'receipts' => DocumentKind.insurance,
  _ => DocumentKind.other,
};

/// Whether a stage's data form is complete: the common three and its required fields.
bool stageDataComplete(
  CaseStage stage, {
  required String authority,
  required String referenceNo,
  required DateTime? receivedOn,
  required Map<String, String> data,
}) {
  if (stage.guidanceOnly) return true;
  if (authority.trim().isEmpty || referenceNo.trim().isEmpty || receivedOn == null) return false;
  for (final f in stage.fields) {
    final v = (data[f.key] ?? '').trim();
    if (f.required && v.isEmpty) return false;
    if (f.key == 'judgment_summary' && v.isNotEmpty && v.length < 10) return false;
  }
  return true;
}
