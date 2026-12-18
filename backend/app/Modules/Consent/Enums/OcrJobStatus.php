<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum OcrJobStatus: string
{
    case Pending = 'pending';
    case Processing = 'processing';
    case Completed = 'completed';
    case Failed = 'failed';
}
