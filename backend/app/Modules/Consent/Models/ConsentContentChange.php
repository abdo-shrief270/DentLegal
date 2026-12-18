<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\ContentChangeType;
use App\Modules\Consent\Enums\ContentLanguage;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * One recorded change of a revision: both texts, the reason and whether it needs review.
 *
 * @property string $id
 * @property string $customization_id
 * @property string $section_ref
 * @property ContentLanguage $lang
 * @property ContentChangeType $change_type
 * @property string|null $original_text
 * @property string|null $new_text
 * @property string|null $reason
 * @property bool $review_flag
 * @property Carbon $created_at
 */
class ConsentContentChange extends Model
{
    use HasUuids;

    public $timestamps = false;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'lang' => ContentLanguage::class,
            'change_type' => ContentChangeType::class,
            'review_flag' => 'boolean',
            'created_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<ConsentCustomization, $this> */
    public function customization(): BelongsTo
    {
        return $this->belongsTo(ConsentCustomization::class, 'customization_id');
    }
}
