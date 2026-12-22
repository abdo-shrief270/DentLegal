<?php

declare(strict_types=1);

namespace App\Modules\Consent\Signing;

use App\Modules\Consent\Enums\SignatoryRole;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentSignatory;
use App\Modules\Consent\Models\ConsentWitness;
use Illuminate\Support\Carbon;

/**
 * SigningSession, the signatory and a witness as docs/dental-consent-api.md §11 shows them. The ID number only as its
 * last 4.
 */
final class SigningSessionPresenter
{
    /** @return array<string, mixed> */
    public static function session(ConsentRecord $record, ConsentCustomization $revision, ?ConsentSignatory $party): array
    {
        return [
            'consent_id' => $record->id,
            'status' => $record->status->value,
            'revision_no' => $revision->revision_no,
            'signatory' => $party === null ? null : self::signatory($party),
            'review_completed_at' => self::time($party?->review_completed_at),
            'signature_captured_at' => self::time($party?->signature_file_id === null ? null : $party->signature_captured_at),
            'confirmed_at' => self::time($party?->confirmed_at),
        ];
    }

    /** @return array{role: string, full_name: string, relation: string|null, id_last4: string|null} */
    public static function signatory(ConsentSignatory $party): array
    {
        return [
            'role' => $party->role->value,
            'full_name' => $party->full_name,
            'relation' => $party->role === SignatoryRole::Patient ? null : $party->relation,
            'id_last4' => $party->id_number === null ? null : substr($party->id_number, -4),
        ];
    }

    /** @return array{id: string, full_name: string, signed_at: string|null} */
    public static function witness(ConsentWitness $witness): array
    {
        return ['id' => $witness->id, 'full_name' => $witness->full_name, 'signed_at' => self::time($witness->signed_at)];
    }

    public static function time(?Carbon $at): ?string
    {
        return $at?->toIso8601ZuluString();
    }
}
