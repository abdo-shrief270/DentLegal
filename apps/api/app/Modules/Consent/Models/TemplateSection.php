<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\EditPolicy;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * @property string $id
 * @property string $version_id
 * @property int $ordinal
 * @property SectionType $section_type
 * @property string|null $dedupe_key
 * @property SectionCondition $condition
 * @property string $body_ar
 * @property string $body_en
 * @property EditPolicy $edit_policy
 * @property bool $mandatory
 * @property bool $review_on_change
 */
class TemplateSection extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'ordinal' => 'integer',
            'section_type' => SectionType::class,
            'condition' => SectionCondition::class,
            'edit_policy' => EditPolicy::class,
            'mandatory' => 'boolean',
            'review_on_change' => 'boolean',
        ];
    }

    /** @return BelongsTo<TemplateVersion, $this> */
    public function version(): BelongsTo
    {
        return $this->belongsTo(TemplateVersion::class, 'version_id');
    }
}
