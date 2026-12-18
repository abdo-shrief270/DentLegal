<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum ClinicStatus: string
{
    case Active = 'active';
    case Archived = 'archived';
}
