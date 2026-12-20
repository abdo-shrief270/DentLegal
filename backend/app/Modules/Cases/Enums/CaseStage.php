<?php

declare(strict_types=1);

namespace App\Modules\Cases\Enums;

/**
 * The client's eight response types, one per procedural stage (complaint → investigation → settlement → defense
 * memo → appeal; disciplinary track, grievance, insurance). A stage can be added only once its template exists:
 * today the statement (إفادة), which is also asked for again during an investigation.
 */
enum CaseStage: string
{
    case Statement = 'statement';
    case Investigation = 'investigation';
    case Settlement = 'settlement';
    case DefenseMemo = 'defense_memo';
    case Appeal = 'appeal';
    case Disciplinary = 'disciplinary';
    case Grievance = 'grievance';
    case InsuranceClaim = 'insurance_claim';

    /** The draft format, or null while the client's template is pending. */
    public function responseType(): ?string
    {
        return match ($this) {
            self::Statement => 'statement',
            default => null,
        };
    }

    public function available(): bool
    {
        return $this->responseType() !== null;
    }

    public function label(): string
    {
        return match ($this) {
            self::Statement => 'إفادة',
            self::Investigation => 'تحقيق',
            self::Settlement => 'صلح',
            self::DefenseMemo => 'مذكرة الدفاع',
            self::Appeal => 'استئناف',
            self::Disciplinary => 'حق عام (مخالفة مهنية)',
            self::Grievance => 'تظلم',
            self::InsuranceClaim => 'مطالبة التأمين',
        };
    }
}
