<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\IdentifierType;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * A national ID or medical file number: encrypted value, keyed hash for exact search, last four characters for display.
 *
 * @property string $id
 * @property string $patient_id
 * @property string $doctor_id
 * @property string $clinic_id
 * @property IdentifierType $type
 * @property string $value
 * @property string $value_hash
 * @property string|null $last4
 */
class PatientIdentifier extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected $hidden = ['value_hash'];

    protected function casts(): array
    {
        return [
            'type' => IdentifierType::class,
            'value' => 'encrypted',
        ];
    }

    /** @return BelongsTo<Patient, $this> */
    public function patient(): BelongsTo
    {
        return $this->belongsTo(Patient::class);
    }
}
