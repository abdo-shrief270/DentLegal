<?php

declare(strict_types=1);

namespace App\Modules\Consent\Support;

use App\Modules\Identity\Support\ActivationCode;

/**
 * The one-time code a clinic gives an employee (docs/dental-consent-api.md §2). Same shape and alphabet as the
 * dentist activation code (XXXX-XXXX), valid 72 hours, stored only as an HMAC bound to the phone number. The HMAC
 * has its own prefix, so a dentist activation code can never be used here or the other way round.
 */
final class StaffAccessCode
{
    public const TTL_HOURS = 72;

    public static function generate(): string
    {
        return ActivationCode::generate();
    }

    public static function hashFor(string $phoneE164, string $code): string
    {
        return hash_hmac('sha256', 'dc-staff|'.$phoneE164.'|'.ActivationCode::normalize($code), (string) config('app.key'));
    }
}
