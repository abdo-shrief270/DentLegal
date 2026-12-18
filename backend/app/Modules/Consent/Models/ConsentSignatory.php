<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\SignatoryRole;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * Who signed a consent, with their signature and fingerprint drawing. Frozen once the consent is signed.
 *
 * @property string $id
 * @property string $consent_id
 * @property SignatoryRole $role
 * @property string $full_name
 * @property string|null $relation
 * @property string|null $id_number
 * @property string|null $signature_file_id
 * @property string|null $fingerprint_file_id
 * @property Carbon|null $signed_at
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

    /** @return BelongsTo<ConsentFile, $this> */
    public function fingerprintFile(): BelongsTo
    {
        return $this->belongsTo(ConsentFile::class, 'fingerprint_file_id');
    }
}
