<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * One keyed hash per normalised word of a patient's name and per word prefix (DC-D4).
 *
 * @property string $patient_id
 * @property string $token_hash
 */
class PatientNameToken extends Model
{
    // The key is (patient_id, token_hash): rows are written and removed in bulk, never one by one.
    protected $primaryKey = null;

    public $incrementing = false;

    public $timestamps = false;

    protected $guarded = [];

    /** @return BelongsTo<Patient, $this> */
    public function patient(): BelongsTo
    {
        return $this->belongsTo(Patient::class);
    }
}
