<?php

declare(strict_types=1);

namespace App\Modules\Consent\Finalization;

/**
 * The verification reference printed on every page of the final PDF (docs/dental-consent-api.md §12.1):
 * `DCV-` and 10 random Crockford base32 characters (no I, L, O, U), about 50 bits. Uniqueness is the column's
 * unique index; a clash fails the finalisation, which can simply be retried.
 */
final class VerificationCode
{
    public const ALPHABET = '0123456789ABCDEFGHJKMNPQRSTVWXYZ';

    public const PATTERN = '/^DCV-[0-9A-HJKMNP-TV-Z]{10}$/';

    public static function generate(): string
    {
        $code = 'DCV-';
        for ($i = 0; $i < 10; $i++) {
            $code .= self::ALPHABET[random_int(0, 31)];
        }

        return $code;
    }
}
