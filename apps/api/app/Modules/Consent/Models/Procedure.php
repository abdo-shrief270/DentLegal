<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * @property string $id
 * @property string $specialty_id
 * @property string $code
 * @property string $name_ar
 * @property string $name_en
 * @property bool $local_anaesthesia_default
 * @property bool $radiography_default
 * @property bool $active
 */
class Procedure extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'local_anaesthesia_default' => 'boolean',
            'radiography_default' => 'boolean',
            'active' => 'boolean',
        ];
    }

    /** @return BelongsTo<DentalSpecialty, $this> */
    public function specialty(): BelongsTo
    {
        return $this->belongsTo(DentalSpecialty::class, 'specialty_id');
    }

    /** @return HasMany<ConsentTemplate, $this> */
    public function templates(): HasMany
    {
        return $this->hasMany(ConsentTemplate::class);
    }
}
