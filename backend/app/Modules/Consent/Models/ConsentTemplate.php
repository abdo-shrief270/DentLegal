<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Enums\TemplateStatus;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;

/**
 * A template of the central library. Its text lives in versions; a module is never selectable on its own.
 *
 * @property string $id
 * @property string $code
 * @property TemplateKind $kind
 * @property string|null $specialty_id
 * @property string|null $procedure_id
 * @property string $title_ar
 * @property string $title_en
 * @property bool $selectable
 * @property TemplateStatus $status
 * @property string|null $current_version_id
 */
class ConsentTemplate extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'kind' => TemplateKind::class,
            'status' => TemplateStatus::class,
            'selectable' => 'boolean',
        ];
    }

    /** @return BelongsTo<DentalSpecialty, $this> */
    public function specialty(): BelongsTo
    {
        return $this->belongsTo(DentalSpecialty::class, 'specialty_id');
    }

    /** @return BelongsTo<Procedure, $this> */
    public function procedure(): BelongsTo
    {
        return $this->belongsTo(Procedure::class);
    }

    /** @return HasMany<TemplateVersion, $this> */
    public function versions(): HasMany
    {
        return $this->hasMany(TemplateVersion::class, 'template_id');
    }

    /** @return BelongsTo<TemplateVersion, $this> */
    public function currentVersion(): BelongsTo
    {
        return $this->belongsTo(TemplateVersion::class, 'current_version_id');
    }
}
