<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum TemplateVersionStatus: string
{
    case Draft = 'draft';
    case Published = 'published';
    case Archived = 'archived';
}
