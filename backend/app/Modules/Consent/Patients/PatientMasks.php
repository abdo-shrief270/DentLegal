<?php

declare(strict_types=1);

namespace App\Modules\Consent\Patients;

/**
 * How a mobile is shown (docs/dental-consent-api.md §9.2, §9.5): masked everywhere, the patient record and the
 * document included; only the last four digits are readable. (The document shows the national ID in full; lists and
 * search show its last four digits only.)
 */
final class PatientMasks
{
    public const DOT = '•';

    /** `+966551234417` → `05•• ••• 4417`, the contract's fixed mask: only the last four digits are readable. */
    public static function mobile(?string $e164): ?string
    {
        if ($e164 === null || preg_match('/^\+9665[0-9]{8}$/', $e164) !== 1) {
            return null;
        }

        return '05'.str_repeat(self::DOT, 2).' '.str_repeat(self::DOT, 3).' '.substr($e164, -4);
    }
}
