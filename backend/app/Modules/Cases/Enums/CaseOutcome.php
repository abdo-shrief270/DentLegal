<?php

declare(strict_types=1);

namespace App\Modules\Cases\Enums;

/** How the case ended (the client's nine final outcomes), recorded by the dentist on the first stage. */
enum CaseOutcome: string
{
    case Dismissed = 'dismissed';
    case Settled = 'settled';
    case LiabilityFound = 'liability_found';
    case NoLiability = 'no_liability';
    case Appealed = 'appealed';
    case ProfessionalViolation = 'professional_violation';
    case Grievance = 'grievance';
    case InsuranceClaim = 'insurance_claim';
    case InsuranceDispute = 'insurance_dispute';

    public function label(): string
    {
        return match ($this) {
            self::Dismissed => 'حفظ الشكوى',
            self::Settled => 'الصلح والتسوية',
            self::LiabilityFound => 'الحكم بثبوت الخطأ الطبي',
            self::NoLiability => 'الحكم بعدم ثبوت الخطأ الطبي',
            self::Appealed => 'الاستئناف والنقض',
            self::ProfessionalViolation => 'مخالفة مهنية',
            self::Grievance => 'التظلم أمام ديوان المظالم',
            self::InsuranceClaim => 'المطالبة التأمينية',
            self::InsuranceDispute => 'النزاع التأميني',
        };
    }
}
