<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * Groups a treatment consent with its general-anaesthesia consent.
 *
 * @property string $id
 * @property string $doctor_id
 * @property string $clinic_id
 * @property string $patient_id
 * @property bool $ga_planned
 * @property string|null $idempotency_key
 */
class TreatmentEpisode extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'ga_planned' => 'boolean',
        ];
    }

    /** @return BelongsTo<Patient, $this> */
    public function patient(): BelongsTo
    {
        return $this->belongsTo(Patient::class);
    }

    /** @return HasMany<ConsentRecord, $this> */
    public function consents(): HasMany
    {
        return $this->hasMany(ConsentRecord::class, 'episode_id');
    }
}
