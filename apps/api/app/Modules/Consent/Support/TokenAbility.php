<?php

declare(strict_types=1);

namespace App\Modules\Consent\Support;

/** Sanctum token abilities accepted by the Dental Consent routes. */
final class TokenAbility
{
    /** The ability of every doctor token (config dentlegal.tokens.abilities). */
    public const DENTIST = 'dentist';

    /** The only ability of a clinic employee's token, so every DentLegal route refuses it. */
    public const CLINIC_STAFF = 'clinic_staff';
}
