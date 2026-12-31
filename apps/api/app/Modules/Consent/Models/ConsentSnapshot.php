<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * Written once at finalisation: the final text, the doctor, the clinic and the logo as they were. Insert-only.
 *
 * @property string $consent_id
 * @property array<string, mixed> $content
 * @property array<string, mixed> $doctor
 * @property array<string, mixed> $clinic
 * @property string|null $logo_file_id
 * @property string|null $json_file_id
 * @property array<int|string, mixed> $template_versions
 * @property Carbon $created_at
 */
class ConsentSnapshot extends Model
{
    protected $primaryKey = 'consent_id';

    public $incrementing = false;

    protected $keyType = 'string';

    public $timestamps = false;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'content' => 'array',
            'doctor' => 'array',
            'clinic' => 'array',
            'template_versions' => 'array',
            'created_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<ConsentRecord, $this> */
    public function consent(): BelongsTo
    {
        return $this->belongsTo(ConsentRecord::class, 'consent_id');
    }

    /** @return BelongsTo<ConsentFile, $this> */
    public function logoFile(): BelongsTo
    {
        return $this->belongsTo(ConsentFile::class, 'logo_file_id');
    }
}
