<?php

declare(strict_types=1);

namespace App\Modules\Cases\Enums;

/**
 * The stages of a complaint, in the order they usually come. The dentist picks the stage a case is at when it starts,
 * and adds the next ones as the complaint moves on. Every stage but the settlement gets its own draft format
 * (`responseType`, ai-svc RESPONSE_SECTIONS); the settlement is guidance only: no analysis, no draft, no credits.
 */
enum CaseStage: string
{
    case ReportStatement = 'report_statement';
    case InvestigationStatement = 'investigation_statement';
    case Settlement = 'settlement';
    case CourtMemo = 'court_memo';
    case ConvictionAppeal = 'conviction_appeal';
    case ConvictionSupremeCourt = 'conviction_supreme_court';
    case ViolationObjection = 'violation_objection';
    case DisciplineAppeal = 'discipline_appeal';
    case DisciplineSupremeCourt = 'discipline_supreme_court';
    case InsuranceClaim = 'insurance_claim';

    public function group(): CaseStageGroup
    {
        return match ($this) {
            self::ReportStatement, self::InvestigationStatement => CaseStageGroup::Statement,
            self::Settlement => CaseStageGroup::Settlement,
            self::InsuranceClaim => CaseStageGroup::Insurance,
            default => CaseStageGroup::Court,
        };
    }

    /** The draft format, or null for the settlement (guidance only). */
    public function responseType(): ?string
    {
        return $this === self::Settlement ? null : $this->value;
    }

    public function guidanceOnly(): bool
    {
        return $this->responseType() === null;
    }

    /** Whether the stage answers a judgment or decision (its data asks for it). */
    public function answersADecision(): bool
    {
        return in_array($this, [self::ConvictionAppeal, self::ConvictionSupremeCourt, self::ViolationObjection, self::DisciplineAppeal, self::DisciplineSupremeCourt], true);
    }

    public function label(): string
    {
        return match ($this) {
            self::ReportStatement => 'إفادة البلاغ',
            self::InvestigationStatement => 'إفادة محضر التحقيق',
            self::Settlement => 'التسوية والصلح',
            self::CourtMemo => 'القضاء وإنشاء المذكرة',
            self::ConvictionAppeal => 'الاعتراض على الإدانة · استئناف',
            self::ConvictionSupremeCourt => 'الاعتراض على الإدانة · المحكمة العليا',
            self::ViolationObjection => 'الاعتراض على المخالفة',
            self::DisciplineAppeal => 'التظلم من التأديب · استئناف ديوان المظالم',
            self::DisciplineSupremeCourt => 'التظلم من التأديب · المحكمة العليا بديوان المظالم',
            self::InsuranceClaim => 'المطالبة بالتعويض من شركة التأمين',
        };
    }

    /**
     * Where the complaint usually goes from here (a hint for the app, not a rule).
     *
     * @return list<self>
     */
    public function usualNext(): array
    {
        return match ($this) {
            self::ReportStatement => [self::InvestigationStatement, self::Settlement, self::CourtMemo],
            self::InvestigationStatement => [self::Settlement, self::CourtMemo, self::ViolationObjection],
            self::Settlement => [self::CourtMemo],
            self::CourtMemo => [self::ConvictionAppeal, self::ViolationObjection, self::InsuranceClaim],
            self::ConvictionAppeal => [self::ConvictionSupremeCourt, self::InsuranceClaim],
            self::ConvictionSupremeCourt => [self::InsuranceClaim],
            self::ViolationObjection => [self::DisciplineAppeal],
            self::DisciplineAppeal => [self::DisciplineSupremeCourt],
            self::DisciplineSupremeCourt, self::InsuranceClaim => [],
        };
    }

    /**
     * The documents this stage's file needs (a checklist in the app; the analysis needs at least one document).
     *
     * @return list<array{key: string, label: string, required: bool}>
     */
    public function documents(): array
    {
        $record = ['key' => 'medical_record', 'label' => 'السجل الطبي للمريض', 'required' => true];
        $xrays = ['key' => 'radiographs', 'label' => 'الأشعة والتقارير', 'required' => false];

        return match ($this) {
            self::ReportStatement => [
                ['key' => 'complaint', 'label' => 'صورة البلاغ أو الشكوى', 'required' => true], $record, $xrays,
                ['key' => 'consent', 'label' => 'نموذج الإقرار والموافقة', 'required' => false],
            ],
            self::InvestigationStatement => [
                ['key' => 'summons', 'label' => 'خطاب الاستدعاء أو أسئلة التحقيق', 'required' => true], $record, $xrays,
                ['key' => 'previous_statement', 'label' => 'الإفادة السابقة', 'required' => false],
            ],
            self::Settlement => [],
            self::CourtMemo => [
                ['key' => 'claim', 'label' => 'صحيفة الدعوى أو خطاب الإحالة', 'required' => true], $record,
                ['key' => 'expert_report', 'label' => 'تقرير اللجنة أو الخبير', 'required' => false],
                ['key' => 'previous_statement', 'label' => 'الإفادات السابقة', 'required' => false],
            ],
            self::ConvictionAppeal, self::ConvictionSupremeCourt => [
                ['key' => 'judgment', 'label' => 'صورة الحكم المعترض عليه', 'required' => true],
                ['key' => 'previous_memo', 'label' => 'المذكرات السابقة', 'required' => false], $record,
            ],
            self::ViolationObjection => [
                ['key' => 'decision', 'label' => 'قرار المخالفة', 'required' => true], $record,
                ['key' => 'previous_statement', 'label' => 'الإفادات السابقة', 'required' => false],
            ],
            self::DisciplineAppeal, self::DisciplineSupremeCourt => [
                ['key' => 'decision', 'label' => 'القرار أو الحكم التأديبي', 'required' => true],
                ['key' => 'previous_memo', 'label' => 'التظلمات والمذكرات السابقة', 'required' => false], $record,
            ],
            self::InsuranceClaim => [
                ['key' => 'policy', 'label' => 'وثيقة التأمين', 'required' => true],
                ['key' => 'judgment', 'label' => 'الحكم أو القرار بالتعويض', 'required' => true],
                ['key' => 'receipts', 'label' => 'إيصالات السداد', 'required' => false],
            ],
        };
    }
}
