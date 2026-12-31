<?php

declare(strict_types=1);

namespace App\Modules\Consent\Models;

use App\Modules\Consent\Enums\ProposalStatus;
use App\Modules\Identity\Models\User;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * A doctor's suggestion for the central library (docs/dental-consent-api.md §10): one submission, one template, one
 * item per changed section and language. Section text only, never patient data.
 *
 * @property string $id
 * @property string|null $consent_id
 * @property string $template_id
 * @property string|null $version_id
 * @property string|null $reason the doctor's note
 * @property string $proposed_by
 * @property ProposalStatus $status
 * @property string|null $decided_by
 * @property Carbon|null $decided_at
 * @property string|null $decision_note
 * @property string|null $result_version_id
 * @property Carbon $created_at
 * @property Carbon $updated_at
 */
class TemplateChangeProposal extends Model
{
    use HasUuids;

    protected $guarded = [];

    protected function casts(): array
    {
        return [
            'status' => ProposalStatus::class,
            'decided_at' => 'datetime',
        ];
    }

    /** @return BelongsTo<ConsentTemplate, $this> */
    public function template(): BelongsTo
    {
        return $this->belongsTo(ConsentTemplate::class, 'template_id');
    }

    /** @return BelongsTo<TemplateVersion, $this> */
    public function version(): BelongsTo
    {
        return $this->belongsTo(TemplateVersion::class, 'version_id');
    }

    /** @return BelongsTo<TemplateVersion, $this> */
    public function resultVersion(): BelongsTo
    {
        return $this->belongsTo(TemplateVersion::class, 'result_version_id');
    }

    /** @return HasMany<TemplateChangeProposalItem, $this> */
    public function items(): HasMany
    {
        return $this->hasMany(TemplateChangeProposalItem::class, 'proposal_id')->orderBy('ordinal');
    }

    /** @return BelongsTo<User, $this> */
    public function proposer(): BelongsTo
    {
        return $this->belongsTo(User::class, 'proposed_by');
    }

    /** @return BelongsTo<User, $this> */
    public function decider(): BelongsTo
    {
        return $this->belongsTo(User::class, 'decided_by');
    }
}
