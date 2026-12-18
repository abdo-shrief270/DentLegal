<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

/** Arabic and English side by side, or one after the other. */
enum LanguageLayout: string
{
    case SideBySide = 'side_by_side';
    case Sequential = 'sequential';
}
