<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Resources;

use App\Modules\Consent\Enums\IdentifierType;
use App\Modules\Consent\Models\Patient;
use App\Modules\Consent\Models\PatientIdentifier;
use App\Modules\Consent\Patients\PatientInput;
use App\Modules\Consent\Patients\PatientMasks;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * A patient as the contract shows it (docs/dental-consent-api.md §4, §9.2): a national ID only as its last four
 * digits, a file number in full, the mobile as its last four digits (and, for one patient, masked). The mobile is not
 * listed in `identifiers`. Load `identifiers` and the `consents` count first (PatientDirectory::presentable).
 *
 * @mixin Patient
 */
final class PatientResource extends JsonResource
{
    private bool $withMaskedMobile = false;

    /** `GET /dc/patients/{patient}` also shows the mobile masked (`05• ••• 4417`); lists never do. */
    public function withMaskedMobile(): self
    {
        $this->withMaskedMobile = true;

        return $this;
    }

    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        $mobile = $this->identifiers->first(fn (PatientIdentifier $i): bool => $i->type === IdentifierType::Mobile);

        return [
            'id' => $this->id,
            'full_name' => $this->full_name,
            'identifiers' => $this->identifiers
                ->reject(fn (PatientIdentifier $i): bool => $i->type === IdentifierType::Mobile)
                ->sortBy(fn (PatientIdentifier $i): int => $i->type === IdentifierType::NationalId ? 0 : 1)
                ->map(fn (PatientIdentifier $i): array => $i->type === IdentifierType::NationalId
                    ? ['type' => $i->type->value, 'last4' => $i->last4]
                    : ['type' => $i->type->value, 'value' => $i->value])
                ->values()->all(),
            'mobile_last4' => $mobile?->last4,
            ...$this->withMaskedMobile ? ['mobile_masked' => PatientMasks::mobile($mobile?->value)] : [],
            'mobile_owner' => $this->mobile_owner ?? 'patient',
            'age' => $this->age === null ? null : (int) $this->age,
            'sex' => in_array($this->sex, PatientInput::SEXES, true) ? $this->sex : null,
            'consents_count' => (int) ($this->consents_count ?? 0),
            'created_at' => $this->created_at->toIso8601ZuluString(),
        ];
    }
}
