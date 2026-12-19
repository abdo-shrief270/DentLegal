<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\SignatoryRole;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * Who signs a consent, and the signing session (docs/dental-consent-api.md §11): when the text was read to the end,
 * the temporary signature, and the confirmation of the exact revision and document. Name and ID number are encrypted.
 * Frozen once the consent is signed, except that the signature file may then be dropped.
 *
 * @property string $id
 * @property string $consent_id
 * @property SignatoryRole $role
 * @property string $full_name
 * @property string|null $relation
 * @property string|null $id_number
 * @property string|null $signature_file_id
 * @property string|null $signature_sha256
 * @property Carbon|null $signed_at
 * @property Carbon|null $review_completed_at
 * @property Carbon|null $signature_captured_at
 * @property Carbon|null $confirmed_at
 * @property int|null $confirmed_revision_no
 * @property string|null $document_sha256
 * @property string|null $decline_reason
 * @property Carbon $created_at
 * @property Carbon $updated_at
 */
class ConsentSignatory extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'role' => SignatoryRole::class,
            'full_name' => 'encrypted',
            'id_number' => 'encrypted',
            'signed_at' => 'datetime',
            'review_completed_at' => 'datetime',
            'signature_captured_at' => 'datetime',
            'confirmed_at' => 'datetime',
            'confirmed_revision_no' => 'integer',
        ];
    }

    /** @return BelongsTo<ConsentRecord, $this> */
    public function consent(): BelongsTo
    {
        return $this->belongsTo(ConsentRecord::class, 'consent_id');
    }

    /** @return BelongsTo<ConsentFile, $this> */
    public function signatureFile(): BelongsTo
    {
        return $this->belongsTo(ConsentFile::class, 'signature_file_id');
    }
}
