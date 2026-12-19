<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

/** The result of re-checking one consent's event chain. `reason` is a code, never row content. */
final class ChainVerification
{
    private function __construct(
        public readonly string $consentId,
        public readonly bool $ok,
        public readonly int $checked,
        public readonly ?int $brokenAtEventId,
        public readonly ?string $reason,
    ) {}

    public static function intact(string $consentId, int $checked): self
    {
        return new self($consentId, true, $checked, null, null);
    }

    public static function broken(string $consentId, int $checked, ?int $eventId, string $reason): self
    {
        return new self($consentId, false, $checked, $eventId, $reason);
    }
}
