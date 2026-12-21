<?php

declare(strict_types=1);

namespace App\Modules\Cases\Enums;

/** How the case ended, recorded by the dentist on the first stage (CaseStageGroup::outcomes says which fit where). */
enum CaseOutcome: string
{
    case Dismissed = 'dismissed';
    case Settled = 'settled';
    case Acquitted = 'acquitted';
    case Convicted = 'convicted';
    case Compensated = 'compensated';

    public function label(): string
    {
        return match ($this) {
            self::Dismissed => 'حفظ الشكوى',
            self::Settled => 'التسوية والصلح',
            self::Acquitted => 'البراءة',
            self::Convicted => 'الإدانة',
            self::Compensated => 'التعويض',
        };
    }
}
