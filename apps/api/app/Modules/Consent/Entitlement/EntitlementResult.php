<?php

declare(strict_types=1);

namespace App\Modules\Consent\Entitlement;

/** The answer of a ConsentEntitlement: allowed, or refused with a machine-readable reason. */
final class EntitlementResult
{
    private function __construct(public readonly bool $allowed, public readonly ?string $reason) {}

    public static function allow(): self
    {
        return new self(true, null);
    }

    public static function deny(string $reason): self
    {
        return new self(false, $reason);
    }
}
