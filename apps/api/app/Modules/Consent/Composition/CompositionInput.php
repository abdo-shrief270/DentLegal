<?php

declare(strict_types=1);

namespace App\Modules\Consent\Composition;

use App\Modules\Consent\Enums\ConsentKind;
use InvalidArgumentException;

/**
 * What the composer needs (docs/dental-consent-api.md §8): the record's kind, the procedures in the doctor's order,
 * the answers, and whether the clinic is a demo clinic. `generalTemplateId` is the chosen template of a `general`
 * record. A `ga` record is composed from the GA template that fits the procedures' specialties.
 */
final class CompositionInput
{
    /** @param list<ProcedureSelection> $procedures */
    public function __construct(
        public readonly ConsentKind $kind,
        public readonly array $procedures,
        public readonly bool $localAnaesthesia,
        public readonly bool $radiography,
        public readonly bool $isMinor,
        public readonly bool $demo,
        public readonly ?string $generalTemplateId = null,
    ) {
        if (! in_array($kind, [ConsentKind::Treatment, ConsentKind::General, ConsentKind::Ga], true)) {
            throw new InvalidArgumentException('Only treatment, general and GA records are composed from templates.');
        }
    }
}
