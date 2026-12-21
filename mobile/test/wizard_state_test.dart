import 'package:dentlegal/features/case_wizard/presentation/wizard_controller.dart';
import 'package:dentlegal/features/cases/domain/case_models.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const letter = CaseDocument(id: 'd1', ref: 'D1', name: 'خطاب الشكوى.pdf', kind: DocumentKind.complaintLetter, pages: 2, sizeLabel: '240 ك.ب');
  const record = CaseDocument(id: 'd2', ref: 'D2', name: 'السجل.pdf', kind: DocumentKind.medicalRecord, pages: 3, sizeLabel: '300 ك.ب');
  final details = WizardState(
    step: 2,
    stage: CaseStage.reportStatement,
    authority: 'جهة تجريبية',
    complaintNo: '02871/1448',
    receivedOn: DateTime(2026, 12, 1),
    title: 'قضية تجريبية',
    procedure: 'خلع',
    patientCode: 'P-0001',
    facts: 'وقائع تجريبية بالكامل لأغراض الاختبار فقط.',
  );

  test('flags national IDs and phone numbers in the facts', () {
    expect(const WizardState(facts: 'راجع المريض بتاريخ 12/3 وطلب التعويض').factsContainIdentifier, isFalse);
    expect(const WizardState(facts: 'هوية المريض 1023456789 حسب الملف').factsContainIdentifier, isTrue);
    expect(const WizardState(facts: 'اتصل من الرقم 0551234567 مساءً').factsContainIdentifier, isTrue);
    expect(const WizardState(facts: 'الرقم المرجعي 1023456789012 للملف').factsContainIdentifier, isFalse);
  });

  test('the stage comes first, then its tasks: its data, the case details and its required documents', () {
    expect(const WizardState().stepValid, isFalse);
    expect(const WizardState(stage: CaseStage.courtMemo).stepValid, isTrue);

    expect(details.tasksTotal, 4, reason: 'stage data, case details, the complaint and the medical record');
    expect(details.tasksDone, 2);
    expect(details.stepValid, isFalse);
    final withLetter = details.copyWith(documents: [letter], documentFor: {'d1': 'complaint'});
    expect(withLetter.tasksLeft, 1);
    final complete = withLetter.copyWith(documents: [letter, record], documentFor: {'d1': 'complaint', 'd2': 'medical_record'});
    expect(complete.stepValid, isTrue);
    expect(complete.copyWith(authority: ' ').stepValid, isFalse, reason: 'the body the statement answers is required');

    expect(const WizardState(step: 3, confirmAccuracy: true).stepValid, isFalse);
    expect(const WizardState(step: 3, confirmAccuracy: true, confirmProcessing: true).stepValid, isTrue);
  });

  test('an objection needs the judgment; a settlement needs no data or documents', () {
    final appeal = details.copyWith(stage: CaseStage.convictionAppeal, documents: [letter], documentFor: {'d1': 'judgment'});
    expect(appeal.stageDataDone, isFalse);
    final withJudgment = appeal.copyWith(stageData: {'judgment_date': '2026-11-30', 'judgment_summary': 'إلزام الطبيب بتعويض المريض.'});
    expect(withJudgment.stageDataDone, isTrue);
    expect(withJudgment.cleanStageData.keys, ['judgment_date', 'judgment_summary']);

    final settlement = details.copyWith(stage: CaseStage.settlement, authority: '', complaintNo: '');
    expect(settlement.tasksTotal, 2);
    expect(settlement.stepValid, isTrue, reason: 'no documents for a settlement');
    expect(settlement.copyWith(step: 3, confirmAccuracy: true).stepValid, isTrue, reason: 'no AI processing to agree to');
  });
}
