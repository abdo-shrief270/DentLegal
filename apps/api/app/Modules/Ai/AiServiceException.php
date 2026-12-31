<?php

declare(strict_types=1);

namespace App\Modules\Ai;

use RuntimeException;

/**
 * ai-svc could not be reached or answered with an error. `retryable` drives job retries. `run` holds the calls
 * made before the error ({llm, cost_usd}), so their cost is recorded even though the request failed.
 */
final class AiServiceException extends RuntimeException
{
    /** @param  array<string, mixed>  $run */
    public function __construct(
        string $message,
        public readonly string $errorCode = 'ai_unavailable',
        public readonly bool $retryable = true,
        ?\Throwable $previous = null,
        public readonly array $run = [],
        /** ai-svc's own explanation (`error.message`), e.g. what is wrong in an uploaded source. */
        public readonly string $detail = '',
    ) {
        parent::__construct($message, 0, $previous);
    }
}
