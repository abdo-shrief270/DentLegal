<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * A certified signature of a consent's PDF. Empty until a provider exists (§8.7).
 *
 * @property string $id
 * @property string $consent_id
 * @property string $provider
 * @property string $status
 * @property string|null $reference
 * @property array<string, mixed>|null $certificate_info
 * @property Carbon $created_at
 */
class DigitalSignatureRecord extends Model
{
    use HasUuids;

    public $timestamps = false;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'certificate_info' => 'array',
            'created_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<ConsentRecord, $this> */
    public function consent(): BelongsTo
    {
        return $this->belongsTo(ConsentRecord::class, 'consent_id');
    }
}
