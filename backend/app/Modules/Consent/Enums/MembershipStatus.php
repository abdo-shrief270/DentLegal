<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum MembershipStatus: string
{
    case Active = 'active';
    case Suspended = 'suspended';
    // An invited employee whose access code has not been used yet.
    case Pending = 'pending';
}
