<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

use App\Modules\Consent\Composition\ProcedureSelection;
use App\Modules\Consent\Enums\ConsentKind;
use App\Modules\Consent\Enums\IdentitySource;
use App\Modules\Consent\Enums\LanguageLayout;

/** The validated body of `POST /dc/consents` (docs/dental-consent-api.md §8), or of a correction (§12.3). */
final class NewConsent
{
    /**
     * @param  list<ProcedureSelection>  $procedures
     * @param  array<array-key, mixed>  $fields  A general consent's answers to its template's fields, as sent (checked against the resolved version by CreateConsent).
     */
    public function __construct(
        public readonly string $patientId,
        public readonly ConsentKind $kind,
        public readonly ?string $generalTemplateId,
        public readonly array $procedures,
        public readonly bool $localAnaesthesia,
        public readonly bool $radiography,
        public readonly bool $gaPlanned,
        public readonly bool $isMinor,
        public readonly LanguageLayout $layout,
        public readonly IdentitySource $identitySource,
        public readonly ?string $ocrJobId,
        public readonly bool $idDocumentChecked = false,
        // §12.3: a corrected consent names the signed record it replaces.
        public readonly ?string $supersedesId = null,
        // «القسم / الوحدة» of the form's header, as typed.
        public readonly ?string $department = null,
        public readonly array $fields = [],
    ) {}
}
