<?php

declare(strict_types=1);

namespace App\Modules\Identity\Support;

/**
 * One-time activation codes for dentists (no SMS or email, decided 6 Dec 2026): the admin sends the code by hand,
 * the dentist enters it in the app with their phone number and chooses a password. 8 characters from an alphabet
 * without look-alikes (0/O, 1/I/L), shown as XXXX-XXXX. Stored only as an HMAC keyed with APP_KEY and bound to the
 * phone number, so a copy of the database can't be brute-forced offline and a code works for one number only.
 */
final class ActivationCode
{
    private const ALPHABET = 'ABCDEFGHJKMNPQRSTUVWXYZ23456789';

    public static function generate(): string
    {
        $chars = '';
        for ($i = 0; $i < 8; $i++) {
            $chars .= self::ALPHABET[random_int(0, strlen(self::ALPHABET) - 1)];
        }

        return substr($chars, 0, 4).'-'.substr($chars, 4);
    }

    /** "abcd 2345", "ABCD-2345" and "abcd2345" are the same code. */
    public static function normalize(string $code): string
    {
        return strtoupper((string) preg_replace('/[^A-Za-z0-9]/', '', $code));
    }

    public static function hashFor(string $phoneE164, string $code): string
    {
        return hash_hmac('sha256', 'activation|'.$phoneE164.'|'.self::normalize($code), (string) config('app.key'));
    }
}
