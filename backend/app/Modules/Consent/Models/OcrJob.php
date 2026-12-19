<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\OcrJobStatus;
use App\Modules\Consent\Support\TextArray;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * One reading of an examination sheet. Keeps confidences and which fields were corrected, never the values.
 *
 * @property string $id
 * @property string $clinic_id
 * @property string $doctor_id
 * @property string $created_by
 * @property string|null $patient_id
 * @property OcrJobStatus $status
 * @property array<string, float>|null $field_confidences
 * @property list<string> $corrected_fields
 * @property string|null $image_file_id
 * @property int|null $image_width
 * @property int|null $image_height
 * @property string|null $error_code
 * @property Carbon|null $completed_at
 * @property Carbon $created_at
 * @property Carbon $updated_at
 */
class OcrJob extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'status' => OcrJobStatus::class,
            'field_confidences' => 'array',
            'corrected_fields' => TextArray::class,
            'image_width' => 'integer',
            'image_height' => 'integer',
            'completed_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<Clinic, $this> */
    public function clinic(): BelongsTo
    {
        return $this->belongsTo(Clinic::class);
    }

    /** @return BelongsTo<ConsentFile, $this> */
    public function image(): BelongsTo
    {
        return $this->belongsTo(ConsentFile::class, 'image_file_id');
    }
}
