<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * A logo uploaded for a clinic, stored re-encoded as PNG in the vault.
 *
 * @property string $id
 * @property string $clinic_id
 * @property string $file_id
 * @property int $width_px
 * @property int $height_px
 * @property string $original_mime
 * @property string $uploaded_by
 * @property Carbon $created_at
 * @property-read ConsentFile $file
 */
class ClinicLogo extends Model
{
    use HasUuids;

    public $timestamps = false;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'width_px' => 'integer',
            'height_px' => 'integer',
            'created_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<Clinic, $this> */
    public function clinic(): BelongsTo
    {
        return $this->belongsTo(Clinic::class);
    }

    /** @return BelongsTo<ConsentFile, $this> */
    public function file(): BelongsTo
    {
        return $this->belongsTo(ConsentFile::class, 'file_id');
    }
}
