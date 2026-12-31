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
}
