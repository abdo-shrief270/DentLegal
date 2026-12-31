<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\ConsentFileKind;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * A stored object (PDF, drawing, export, logo). The bytes are in the vault; rows are insert-only.
 *
 * @property string $id
 * @property string|null $consent_id
 * @property string|null $patient_id the patient an examination sheet was confirmed for
 * @property string $clinic_id
 * @property ConsentFileKind $kind
 * @property string $storage_key
 * @property string $wrapped_key
 * @property string $mime
 * @property int $size_bytes
 * @property string $sha256
 * @property string $created_by
 * @property Carbon $created_at
 */
class ConsentFile extends Model
{
    use HasUuids;

    public $timestamps = false;

    protected $guarded = [];

    protected $hidden = ['storage_key', 'wrapped_key'];

    protected function casts(): array
    {
        return [
            'kind' => ConsentFileKind::class,
            'size_bytes' => 'integer',
            'created_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<ConsentRecord, $this> */
    public function consent(): BelongsTo
    {
        return $this->belongsTo(ConsentRecord::class, 'consent_id');
    }

    /** @return BelongsTo<Clinic, $this> */
    public function clinic(): BelongsTo
    {
        return $this->belongsTo(Clinic::class);
    }
}
