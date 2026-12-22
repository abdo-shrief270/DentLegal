<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * An optional witness of a consent (docs/dental-consent-api.md §11.1): a full name (encrypted, like the signatory's)
 * and a drawn signature, added by the clinic after the signing party confirmed and before the doctor finalises. At
 * most two, in the order they were added. Frozen once the consent is signed, except that the signature file may then
 * be dropped.
 *
 * @property string $id
 * @property string $consent_id
 * @property string $full_name
 * @property string|null $signature_file_id
 * @property string $signature_sha256
 * @property Carbon $signed_at
 * @property string $created_by
 * @property Carbon $created_at
 * @property Carbon $updated_at
 */
class ConsentWitness extends Model
{
    use HasUuids;

    public const MAX = 2;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'full_name' => 'encrypted',
            'signed_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<ConsentRecord, $this> */
    public function consent(): BelongsTo
    {
        return $this->belongsTo(ConsentRecord::class, 'consent_id');
    }

    /**
     * A consent's witnesses in the order they were added.
     *
     * @return Builder<self>
     */
    public static function ofConsent(string $consentId): Builder
    {
        return self::query()->where('consent_id', $consentId)->orderBy('signed_at')->orderBy('id');
    }
}
