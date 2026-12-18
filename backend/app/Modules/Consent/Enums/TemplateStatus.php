<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum TemplateStatus: string
{
    case Active = 'active';
    case Retired = 'retired';
}
