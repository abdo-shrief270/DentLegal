<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum ContentChangeType: string
{
    case Added = 'added';
    case Modified = 'modified';
    case Removed = 'removed';
}
