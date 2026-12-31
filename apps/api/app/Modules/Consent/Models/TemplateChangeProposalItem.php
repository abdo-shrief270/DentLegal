<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\ContentLanguage;
use App\Modules\Consent\Enums\SectionType;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;

/**
 * One section and language of a proposal: the template's text and the text proposed for it, in template form.
 *
 * @property string $id
 * @property string $proposal_id
 * @property int $ordinal
 * @property string $block_key
 * @property string|null $section_id
 * @property int $section_ordinal
 * @property SectionType $section_type
 * @property ContentLanguage $lang
 * @property string $original_text
 * @property string $proposed_text
 */
class TemplateChangeProposalItem extends Model
{
    use HasUuids;

    public $timestamps = false;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'ordinal' => 'integer',
            'section_ordinal' => 'integer',
            'section_type' => SectionType::class,
            'lang' => ContentLanguage::class,
        ];
    }

    /** @return BelongsTo<TemplateChangeProposal, $this> */
    public function proposal(): BelongsTo
    {
        return $this->belongsTo(TemplateChangeProposal::class, 'proposal_id');
    }
}
