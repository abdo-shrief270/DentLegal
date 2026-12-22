<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\LanguageLayout;
use App\Modules\Consent\Enums\TemplateVersionStatus;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * Immutable once published (a database trigger enforces it). Publishing needs both reviewers and the approval date.
 *
 * @property string $id
 * @property string $template_id
 * @property int $version_no
 * @property TemplateVersionStatus $status
 * @property LanguageLayout $layout
 * @property string|null $clinical_reviewer
 * @property string|null $legal_reviewer
 * @property Carbon|null $approved_on
 * @property string|null $published_by
 * @property Carbon|null $published_at
 * @property string|null $content_hash
 * @property list<array<string, mixed>> $fields The `@field` definitions (App\Modules\Consent\Library\TemplateFields).
 */
class TemplateVersion extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'version_no' => 'integer',
            'status' => TemplateVersionStatus::class,
            'layout' => LanguageLayout::class,
            'approved_on' => 'date',
            'published_at' => 'datetime',
            'fields' => 'array',
        ];
    }

    /** @return BelongsTo<ConsentTemplate, $this> */
    public function template(): BelongsTo
    {
        return $this->belongsTo(ConsentTemplate::class, 'template_id');
    }

    /** @return HasMany<TemplateSection, $this> */
    public function sections(): HasMany
    {
        return $this->hasMany(TemplateSection::class, 'version_id');
    }
}
