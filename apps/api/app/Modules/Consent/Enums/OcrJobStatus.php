<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

enum OcrJobStatus: string
{
    case Pending = 'pending';
    case Processing = 'processing';
    case Completed = 'completed';
    case Failed = 'failed';
    /** The values left the cache (15 minutes), or nobody confirmed within a day. */
    case Expired = 'expired';
    case Confirmed = 'confirmed';

    /** The job can still be read by docgen. */
    public function isRunning(): bool
    {
        return $this === self::Pending || $this === self::Processing;
    }
}
