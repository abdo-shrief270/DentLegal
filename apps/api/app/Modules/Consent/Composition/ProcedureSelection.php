<?php

declare(strict_types=1);

namespace App\Modules\Consent\Composition;

/**
 * One procedure the doctor picked, with what they typed for its placeholders (`tooth`, `area`) and their answers to its
 * template's fields as sent (checked against the resolved version by CreateConsent).
 */
final class ProcedureSelection
{
    /**
     * @param  array<string, string|null>  $placeholders
     * @param  array<array-key, mixed>  $fields
     */
    public function __construct(
        public readonly string $procedureId,
        public readonly array $placeholders = [],
        public readonly array $fields = [],
    ) {}
}
