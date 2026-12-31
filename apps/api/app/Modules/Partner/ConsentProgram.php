<?php

declare(strict_types=1);

namespace App\Modules\Partner;

/** Dental Consent's own program as DentLegal knows it: one client, set by the server's settings, off while they are empty. */
final class ConsentProgram
{
    public const CLIENT = 'consent';

    public static function clientSecret(): ?string
    {
        $secret = (string) config('dentlegal.consent_program.client_secret');

        return strlen($secret) < 32 ? null : $secret;
    }

    /** @return list<string> the only addresses a doctor is ever sent back to; compared whole, never by their beginning */
    public static function redirectUris(): array
    {
        return array_values(array_filter(array_map('trim', explode(',', (string) config('dentlegal.consent_program.redirect_uris')))));
    }

    /** Doctors can sign in for it: it can fetch the result, and there is an address to come back to. */
    public static function signInIsOn(): bool
    {
        return self::clientSecret() !== null && self::redirectUris() !== [];
    }
}
