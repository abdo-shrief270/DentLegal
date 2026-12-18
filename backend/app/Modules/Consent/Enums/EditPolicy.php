<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum EditPolicy: string
{
    case Locked = 'locked';
    case Editable = 'editable';
    case AdditionOnly = 'addition_only';
    case DeletionRestricted = 'deletion_restricted';
}
