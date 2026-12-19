<?php

declare(strict_types=1);

namespace App\Modules\Consent\Docgen;

use RuntimeException;
use Throwable;

/**
 * docgen could not be reached, or refused the request. `errorCode` is what an OCR job records (`docgen_unavailable`
 * or `unreadable_image`); `retryable` says whether the same request could succeed later. The message holds the
 * status and nothing from the body, so it is safe to log.
 */
final class DocgenException extends RuntimeException
{
    public const UNAVAILABLE = 'docgen_unavailable';

    public const UNREADABLE_IMAGE = 'unreadable_image';

    public function __construct(
        string $message,
        public readonly string $errorCode = self::UNAVAILABLE,
        public readonly bool $retryable = true,
        ?Throwable $previous = null,
    ) {
        parent::__construct($message, 0, $previous);
    }
}
