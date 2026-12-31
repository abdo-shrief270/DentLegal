import 'package:dl_core/widgets/tone_badge.dart';
import 'package:lucide_icons_flutter/lucide_icons.dart';
import 'package:material_ui/material_ui.dart';

import '../domain/case_models.dart';
import '../domain/case_stages.dart';

/// Arabic labels for case enums (same wording as the prototype and the dashboard).
extension CaseStatusLabel on CaseStatus {
  String get label => switch (this) {
    CaseStatus.draft => 'مسودة',
    CaseStatus.analyzing => 'قيد التحليل الذكي',
    CaseStatus.aiReady => 'مسودة AI جاهزة',
    CaseStatus.lawyerReview => 'لدى المحامي للمراجعة',
    CaseStatus.approved => 'معتمد من المحامي',
    CaseStatus.failed => 'تعذّر التحليل',
  };

  Tone get tone => switch (this) {
    CaseStatus.draft => Tone.gray,
    CaseStatus.analyzing || CaseStatus.aiReady => Tone.violet,
    CaseStatus.lawyerReview => Tone.blue,
    CaseStatus.approved => Tone.gold,
    CaseStatus.failed => Tone.red,
  };

  IconData get icon => switch (this) {
    CaseStatus.draft => LucideIcons.pen,
    CaseStatus.analyzing || CaseStatus.aiReady => LucideIcons.sparkles,
    CaseStatus.lawyerReview => LucideIcons.scale,
    CaseStatus.approved => LucideIcons.badgeCheck,
    CaseStatus.failed => LucideIcons.triangleAlert,
  };

  bool get needsAction => this == CaseStatus.aiReady || this == CaseStatus.approved || this == CaseStatus.failed;
}

extension CaseTypeLabel on CaseType {
  String get label => switch (this) {
    CaseType.complaint => 'شكوى من مريض',
    CaseType.officialNotice => 'استدعاء أو إشعار رسمي',
    CaseType.shariaBoard => 'دعوى أمام الهيئة الصحية الشرعية',
    CaseType.preventive => 'استشارة وقائية',
  };

  String get hint => switch (this) {
    CaseType.complaint => 'وصلني إشعار بشكوى عبر الجهة الصحية',
    CaseType.officialNotice => 'طلب إفادة أو حضور جلسة تحقيق',
    CaseType.shariaBoard => 'قضية محالة للنظر أو صدر فيها قرار',
    CaseType.preventive => 'موقف محتمل قبل وصول شكوى',
  };

  IconData get icon => switch (this) {
    CaseType.complaint => LucideIcons.fileText,
    CaseType.officialNotice => LucideIcons.landmark,
    CaseType.shariaBoard => LucideIcons.gavel,
    CaseType.preventive => LucideIcons.shieldCheck,
  };
}

extension ClaimTypeLabel on ClaimType {
  String get label => switch (this) {
    ClaimType.compensation => 'تعويض مالي (حق خاص)',
    ClaimType.disciplinary => 'مساءلة تأديبية',
    ClaimType.unknown => 'غير محدد',
  };
}

extension RiskLabel on RiskLevel {
  String get label => switch (this) {
    RiskLevel.low => 'مخاطر منخفضة',
    RiskLevel.medium => 'مخاطر متوسطة',
    RiskLevel.high => 'مخاطر مرتفعة',
  };

  Tone get tone => switch (this) {
    RiskLevel.low => Tone.green,
    RiskLevel.medium => Tone.amber,
    RiskLevel.high => Tone.red,
  };
}

extension UrgencyLabel on Urgency {
  String get label => switch (this) {
    Urgency.urgent => 'عاجل',
    Urgency.beforeHearing => 'قبل الإفادة',
    Urgency.normal => 'عند الإمكان',
  };
}

extension PipelineStepLabel on PipelineStep {
  (String title, String detail, IconData icon) get info => switch (this) {
    PipelineStep.ocr => ('استخراج النصوص (OCR)', 'عربي وإنجليزي · طباعة ومسح ضوئي', LucideIcons.scanText),
    PipelineStep.masking => ('إخفاء البيانات التعريفية للمريض', 'قبل أي معالجة بالذكاء الاصطناعي', LucideIcons.shieldCheck),
    PipelineStep.retrieval => ('استرجاع المواد النظامية', 'بحث دلالي ونصي في الأنظمة المفهرسة', LucideIcons.bookOpen),
    PipelineStep.analysis => ('تحليل نقاط القوة والضعف', 'مقارنة الوقائع بالمستندات والمواد', LucideIcons.scale),
    PipelineStep.drafting => ('صياغة مسودة الإفادة', 'صياغة قانونية سعودية رسمية', LucideIcons.fileText),
    PipelineStep.verification => ('التحقق من الاستشهادات', 'كل ادعاء مرتبط بمصدر', LucideIcons.badgeCheck),
  };
}

extension DocumentKindLabel on DocumentKind {
  String get label => switch (this) {
    DocumentKind.complaintLetter => 'خطاب الإبلاغ بالشكوى',
    DocumentKind.medicalRecord => 'الملف الطبي',
    DocumentKind.consentForm => 'إقرار الموافقة',
    DocumentKind.radiology => 'تقرير أشعة',
    DocumentKind.referral => 'خطاب إحالة',
    DocumentKind.insurance => 'وثيقة التأمين',
    DocumentKind.other => 'مستند آخر',
  };
}

extension CaseStageLabel on CaseStage {
  String get label => switch (this) {
    CaseStage.reportStatement => 'إفادة البلاغ',
    CaseStage.investigationStatement => 'إفادة محضر التحقيق',
    CaseStage.settlement => 'التسوية والصلح',
    CaseStage.courtMemo => 'القضاء وإنشاء المذكرة',
    CaseStage.convictionAppeal => 'الاعتراض على الإدانة · استئناف',
    CaseStage.convictionSupremeCourt => 'الاعتراض على الإدانة · المحكمة العليا',
    CaseStage.violationObjection => 'الاعتراض على المخالفة',
    CaseStage.disciplineAppeal => 'التظلم من التأديب · استئناف ديوان المظالم',
    CaseStage.disciplineSupremeCourt => 'التظلم من التأديب · المحكمة العليا بديوان المظالم',
    CaseStage.insuranceClaim => 'المطالبة بالتعويض من شركة تأمين أخطاء المهن الصحية',
  };

  String get hint => switch (this) {
    CaseStage.reportStatement => 'إفادتك للجهة الصحية أو اللجنة عن البلاغ',
    CaseStage.investigationStatement => 'إفادتك في محضر التحقيق والإجابة عن أسئلة المحقق',
    CaseStage.settlement => 'توجيهات قبل جلسة الصلح وأثناءها',
    CaseStage.courtMemo => 'مذكرة الدفاع أمام المحكمة أو اللجنة',
    CaseStage.convictionAppeal => 'لائحة اعتراض على الحكم الابتدائي',
    CaseStage.convictionSupremeCourt => 'طلب نقض حكم الاستئناف',
    CaseStage.violationObjection => 'اعتراض على قرار المخالفة المهنية',
    CaseStage.disciplineAppeal => 'تظلم من القرار التأديبي أمام ديوان المظالم',
    CaseStage.disciplineSupremeCourt => 'اعتراض أمام المحكمة الإدارية العليا',
    CaseStage.insuranceClaim => 'مطالبة شركة التأمين بما حُكم به عليك',
  };

  /// The word under the stage's dot on the journey map.
  String get shortLabel => switch (this) {
    CaseStage.reportStatement || CaseStage.investigationStatement => 'الإفادة',
    CaseStage.settlement => 'الصلح',
    CaseStage.courtMemo => 'القضاء',
    CaseStage.insuranceClaim => 'التأمين',
    _ => 'الاعتراض',
  };

  /// The common fields as this stage names them.
  (String authority, String reference, String date) get commonLabels => switch (group) {
    StageGroup.statement => ('الجهة', 'رقم البلاغ أو الخطاب', 'تاريخ الاستلام'),
    StageGroup.settlement => ('الجهة', 'الرقم', 'التاريخ'),
    StageGroup.court =>
      answersADecision ? ('المحكمة أو الجهة', 'رقم القضية أو القرار', 'تاريخ استلام الحكم') : ('المحكمة أو اللجنة', 'رقم القضية', 'تاريخ الإحالة'),
    StageGroup.insurance => ('شركة التأمين', 'رقم الوثيقة', 'تاريخ إشعار الشركة'),
  };
}

/// The stage name shown for a stage summary: an older first stage of a type without a statement is simply «الرد».
String stageName(CaseStage? stage) => stage?.label ?? 'الرد';

extension StageGroupLabel on StageGroup {
  String get label => switch (this) {
    StageGroup.statement => 'الإفادة',
    StageGroup.settlement => 'الصلح',
    StageGroup.court => 'القضاء والاعتراض',
    StageGroup.insurance => 'التأمين',
  };

  /// What the dentist is facing, on the group's card.
  String get hint => switch (this) {
    StageGroup.statement => 'بلاغ أو تحقيق',
    StageGroup.settlement => 'توجيهات فقط',
    StageGroup.court => 'مذكرة أو اعتراض أو تظلم',
    StageGroup.insurance => 'مطالبة بالتعويض',
  };

  /// How the group can end.
  String get ends => switch (this) {
    StageGroup.statement => 'قد تنتهي بالحفظ',
    StageGroup.settlement => 'توجيهات فقط · قد ينتهي بالتسوية',
    StageGroup.court => 'قد ينتهي بالبراءة أو الإدانة',
    StageGroup.insurance => 'ينتهي بالتعويض',
  };

  /// «ما الذي قد يأتي بعدها؟»
  String get whatsNext => switch (this) {
    StageGroup.statement => 'قد تُحفظ الشكوى بعد الإفادة فتُغلق القضية، أو تُطلب إفادة في التحقيق، أو تُحال إلى الصلح أو القضاء.',
    StageGroup.settlement => 'إن تمت التسوية تُغلق القضية. وإن لم تتم تنتقل إلى القضاء وإنشاء المذكرة.',
    StageGroup.court => 'البراءة تُغلق القضية. والإدانة: الاعتراض بالاستئناف ثم أمام المحكمة العليا، أو المطالبة بالتعويض من شركة التأمين.',
    StageGroup.insurance => 'تنتهي القضية بصرف التعويض من شركة التأمين.',
  };

  Tone get tone => switch (this) {
    StageGroup.statement => Tone.blue,
    StageGroup.settlement => Tone.gold,
    StageGroup.court => Tone.violet,
    StageGroup.insurance => Tone.green,
  };

  IconData get icon => switch (this) {
    StageGroup.statement => LucideIcons.fileText,
    StageGroup.settlement => LucideIcons.handshake,
    StageGroup.court => LucideIcons.scale,
    StageGroup.insurance => LucideIcons.shieldCheck,
  };
}

extension CaseOutcomeLabel on CaseOutcome {
  String get label => switch (this) {
    CaseOutcome.dismissed => 'حفظ الشكوى',
    CaseOutcome.settled => 'التسوية والصلح',
    CaseOutcome.acquitted => 'البراءة',
    CaseOutcome.convicted => 'الإدانة',
    CaseOutcome.compensated => 'التعويض',
  };

  String get hint => switch (this) {
    CaseOutcome.dismissed => 'بعد الإفادة',
    CaseOutcome.settled => 'بعد جلسة الصلح',
    CaseOutcome.acquitted || CaseOutcome.convicted => 'بعد القضاء أو الاعتراض',
    CaseOutcome.compensated => 'بعد المطالبة من شركة التأمين',
  };

  Tone get tone => switch (this) {
    CaseOutcome.dismissed || CaseOutcome.acquitted || CaseOutcome.settled => Tone.green,
    CaseOutcome.convicted => Tone.red,
    CaseOutcome.compensated => Tone.blue,
  };
}
