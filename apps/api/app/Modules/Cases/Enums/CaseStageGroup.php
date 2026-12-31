<?php

declare(strict_types=1);

namespace App\Modules\Cases\Enums;

/**
 * The four parts of a complaint's path. Each group shares one data form in the app and ends in its own outcomes: the
 * statements may end with the complaint dismissed, the settlement with a settlement, the court and objection stages
 * with acquittal or conviction, the insurance claim with compensation.
 */
enum CaseStageGroup: string
{
    case Statement = 'statement';
    case Settlement = 'settlement';
    case Court = 'court';
    case Insurance = 'insurance';

    public function label(): string
    {
        return match ($this) {
            self::Statement => 'الإفادة',
            self::Settlement => 'الصلح',
            self::Court => 'القضاء والاعتراض',
            self::Insurance => 'التأمين',
        };
    }

    /** @return list<CaseOutcome> */
    public function outcomes(): array
    {
        return match ($this) {
            self::Statement => [CaseOutcome::Dismissed],
            self::Settlement => [CaseOutcome::Settled],
            self::Court => [CaseOutcome::Acquitted, CaseOutcome::Convicted],
            self::Insurance => [CaseOutcome::Compensated],
        };
    }
}
