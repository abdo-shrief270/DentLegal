<?php

declare(strict_types=1);

namespace App\Modules\Security\Jobs;

use App\Modules\Security\Support\AlertWebhook;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;

/** The real-time webhook for a high-severity security event, off the request that raised it. */
final class SendSecurityAlert implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    public function __construct(public readonly string $text)
    {
        $this->afterCommit();
    }

    public function handle(): void
    {
        AlertWebhook::send($this->text);
    }
}
