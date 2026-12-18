<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\ContentLanguage;
use App\Modules\Consent\Enums\ProposalStatus;
use App\Modules\Identity\Models\User;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Support\Carbon;

/**
 * A doctor's suggestion for the central library. Section text only, never patient data.
 *
 * @property string $id
 * @property string|null $consent_id
 * @property string $template_id
 * @property string|null $section_id
 * @property ContentLanguage $lang
 * @property string $proposed_text
 * @property string|null $reason
 * @property string $proposed_by
 * @property ProposalStatus $status
 * @property string|null $decided_by
 * @property Carbon|null $decided_at
 * @property string|null $decision_note
 */
class TemplateChangeProposal extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'lang' => ContentLanguage::class,
            'status' => ProposalStatus::class,
            'decided_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<ConsentTemplate, $this> */
    public function template(): BelongsTo
    {
        return $this->belongsTo(ConsentTemplate::class, 'template_id');
    }

    /** @return BelongsTo<TemplateSection, $this> */
    public function section(): BelongsTo
    {
        return $this->belongsTo(TemplateSection::class, 'section_id');
    }

    /** @return BelongsTo<User, $this> */
    public function proposer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'proposed_by');
    }
}
