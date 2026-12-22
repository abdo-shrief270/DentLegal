<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Identity\Models\User;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Support\Carbon;

/**
 * A patient of one doctor in one clinic. The name is encrypted; search goes through keyed hashes.
 *
 * @property string $id
 * @property string $doctor_id
 * @property string $clinic_id
 * @property string $full_name
 * @property string $mobile_owner patient | guardian
 * @property string|null $age encrypted; whole years as written or typed, never computed
 * @property string|null $age_hash
 * @property Carbon|null $age_recorded_at
 * @property string|null $sex encrypted; male | female, typed by staff, never read from the sheet
 * @property string $created_by
 * @property Carbon $created_at
 * @property int|null $consents_count
 */
class Patient extends Model
{
    use HasUuids, SoftDeletes;

    protected $guarded = [];

    protected $hidden = ['age_hash'];

    /** @var array<string, mixed> */
    protected $attributes = ['mobile_owner' => 'patient'];

    protected function casts(): array
    {
        return [
            'full_name' => 'encrypted',
            'age' => 'encrypted',
            'sex' => 'encrypted',
            'age_recorded_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<User, $this> */
    public function doctor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'doctor_id');
    }

    /** @return BelongsTo<Clinic, $this> */
    public function clinic(): BelongsTo
    {
        return $this->belongsTo(Clinic::class);
    }

    /** @return HasMany<PatientIdentifier, $this> */
    public function identifiers(): HasMany
    {
        return $this->hasMany(PatientIdentifier::class);
    }

    /** @return HasMany<PatientNameToken, $this> */
    public function nameTokens(): HasMany
    {
        return $this->hasMany(PatientNameToken::class);
    }

    /** @return HasMany<ConsentRecord, $this> */
    public function consents(): HasMany
    {
        return $this->hasMany(ConsentRecord::class);
    }
}
