<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Resources;

use App\Modules\Consent\Enums\IdentifierType;
use App\Modules\Consent\Models\Patient;
use App\Modules\Consent\Models\PatientIdentifier;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/**
 * A patient as the contract shows it (docs/dental-consent-api.md §4): a national ID only as its last four digits,
 * a file number in full. Load `identifiers` and the `consents` count first (PatientDirectory::presentable).
 *
 * @mixin Patient
 */
final class PatientResource extends JsonResource
{
    /** @return array<string, mixed> */
    public function toArray(Request $request): array
    {
        return [
            'id' => $this->id,
            'full_name' => $this->full_name,
            'identifiers' => $this->identifiers
                ->sortBy(fn (PatientIdentifier $i): int => $i->type === IdentifierType::NationalId ? 0 : 1)
                ->map(fn (PatientIdentifier $i): array => $i->type === IdentifierType::NationalId
                    ? ['type' => $i->type->value, 'last4' => $i->last4]
                    : ['type' => $i->type->value, 'value' => $i->value])
                ->values()->all(),
            'consents_count' => (int) ($this->consents_count ?? 0),
            'created_at' => $this->created_at->toIso8601ZuluString(),
        ];
    }
}
