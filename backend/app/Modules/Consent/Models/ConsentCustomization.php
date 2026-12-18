<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\CustomizationMode;
use App\Modules\Identity\Models\User;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * A numbered revision of one consent's text. The master template is never written to.
 *
 * @property string $id
 * @property string $consent_id
 * @property int $revision_no
 * @property CustomizationMode $mode
 * @property string $author_id
 * @property list<array<string, mixed>> $content
 * @property bool $is_current
 * @property Carbon $created_at
 */
class ConsentCustomization extends Model
{
    use HasUuids;

    public $timestamps = false;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'revision_no' => 'integer',
            'mode' => CustomizationMode::class,
            'content' => 'array',
            'is_current' => 'boolean',
            'created_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<ConsentRecord, $this> */
    public function consent(): BelongsTo
    {
        return $this->belongsTo(ConsentRecord::class, 'consent_id');
    }

    /** @return HasMany<ConsentContentChange, $this> */
    public function changes(): HasMany
    {
        return $this->hasMany(ConsentContentChange::class, 'customization_id');
    }

    /** @return BelongsTo<User, $this> */
    public function author(): BelongsTo
    {
        return $this->belongsTo(User::class, 'author_id');
    }
}
