<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum CustomizationMode: string
{
    case AdditionalText = 'additional_text';
    case Advanced = 'advanced';
    case SavedVersion = 'saved_version';
}
