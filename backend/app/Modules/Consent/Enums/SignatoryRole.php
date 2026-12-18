<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum SignatoryRole: string
{
    case Patient = 'patient';
    case Guardian = 'guardian';
    case Representative = 'representative';
    case Doctor = 'doctor';
}
