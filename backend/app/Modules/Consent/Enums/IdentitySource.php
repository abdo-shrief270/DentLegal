<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum IdentitySource: string
{
    case Ocr = 'ocr';
    case Manual = 'manual';
}
