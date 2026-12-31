<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum ConsentKind: string
{
    case Treatment = 'treatment';
    case General = 'general';
    case Ga = 'ga';
    case Withdrawal = 'withdrawal';
    case Addendum = 'addendum';
}
