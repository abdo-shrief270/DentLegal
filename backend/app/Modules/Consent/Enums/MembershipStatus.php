<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum MembershipStatus: string
{
    case Active = 'active';
    case Suspended = 'suspended';
}
