<?php

declare(strict_types=1);

namespace App\Modules\Consent\Composition;

/** One procedure the doctor picked, with what they typed for its placeholders (`tooth`, `area`). */
final class ProcedureSelection
{
    /** @param array<string, string|null> $placeholders */
    public function __construct(
        public readonly string $procedureId,
        public readonly array $placeholders = [],
    ) {}
}
