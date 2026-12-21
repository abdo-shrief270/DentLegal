<?php

declare(strict_types=1);

namespace App\Modules\Cases\Models;

use App\Modules\Cases\Enums\CaseOutcome;
use App\Modules\Cases\Enums\CaseStage;
use App\Modules\Cases\Enums\CaseStatus;
use App\Modules\Cases\Enums\CaseType;
use App\Modules\Cases\Enums\ClaimType;
use App\Modules\Identity\Models\User;
use App\Modules\Pipeline\Models\Analysis;
use App\Modules\Pipeline\Models\Draft;
use Database\Factories\DentalCaseFactory;
use Illuminate\Database\Eloquent\Collection;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Factories\HasFactory;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Database\Eloquent\Relations\HasOne;
use Illuminate\Database\Eloquent\SoftDeletes;
use Illuminate\Support\Carbon;

/**
 * A dentist's case. Named DentalCase because `case` is a PHP keyword; the table is `cases`.
 *
 * @property string $id
 * @property string $code
 * @property string $dentist_id
 * @property string|null $root_case_id
 * @property string|null $parent_case_id
 * @property CaseStage|null $stage
 * @property array<string, string>|null $stage_data
 * @property CaseOutcome|null $outcome
 * @property string|null $outcome_note
 * @property Carbon|null $outcome_at
 * @property CaseType $case_type
 * @property ClaimType $claim_type
 * @property CaseStatus $status
 * @property string $facts_masked
 * @property array<string, int> $facts_entity_counts
 * @property Carbon $received_on
 * @property Carbon $procedure_date
 * @property Carbon|null $submitted_for_review_at
 * @property Carbon|null $approved_at
 * @property Carbon $created_at
 * @property Carbon $updated_at
 */
class DentalCase extends Model
{
    /** @use HasFactory<DentalCaseFactory> */
    use HasFactory, HasUuids, SoftDeletes;

    protected $table = 'cases';

    protected $fillable = [
        'code', 'dentist_id', 'case_type', 'authority', 'complaint_no', 'received_on', 'title', 'procedure',
        'procedure_date', 'patient_code', 'claim_type', 'facts_masked', 'facts_entity_counts', 'status',
        'root_case_id', 'parent_case_id', 'stage', 'stage_data', 'outcome', 'outcome_note', 'outcome_at',
    ];

    protected $attributes = ['status' => 'draft', 'facts_entity_counts' => '{}'];

    protected function casts(): array
    {
        return [
            'case_type' => CaseType::class,
            'claim_type' => ClaimType::class,
            'status' => CaseStatus::class,
            'stage' => CaseStage::class,
            'stage_data' => 'encrypted:array',
            'outcome' => CaseOutcome::class,
            'outcome_at' => 'datetime',
            'facts_masked' => 'encrypted',
            'facts_entity_counts' => 'array',
            'received_on' => 'date',
            'procedure_date' => 'date',
            'submitted_for_review_at' => 'datetime',
            'approved_at' => 'datetime',
        ];
    }

    protected static function newFactory(): DentalCaseFactory
    {
        return DentalCaseFactory::new();
    }

    /** @return BelongsTo<User, $this> */
    public function dentist(): BelongsTo
    {
        return $this->belongsTo(User::class, 'dentist_id');
    }

    /** @return HasOne<Analysis, $this> */
    public function currentAnalysis(): HasOne
    {
        return $this->hasOne(Analysis::class, 'case_id')->where('is_current', true);
    }

    /** @return HasOne<Draft, $this> */
    public function draft(): HasOne
    {
        return $this->hasOne(Draft::class, 'case_id');
    }

    /** @return BelongsTo<DentalCase, $this> */
    public function root(): BelongsTo
    {
        return $this->belongsTo(self::class, 'root_case_id');
    }

    /**
     * The later stages of a first stage, oldest first.
     *
     * @return HasMany<DentalCase, $this>
     */
    public function laterStages(): HasMany
    {
        return $this->hasMany(self::class, 'root_case_id')->orderBy('created_at')->orderBy('id');
    }

    public function isFirstStage(): bool
    {
        return $this->root_case_id === null;
    }

    public function rootId(): string
    {
        return $this->root_case_id ?? $this->id;
    }

    /**
     * The stage this case answers: the one the dentist picked (every later stage, and first stages since stages could
     * be picked); for an older first stage, the report statement when its type drafts one.
     */
    public function stageKind(): ?CaseStage
    {
        return $this->stage ?? ($this->case_type->responseType() === 'statement' ? CaseStage::ReportStatement : null);
    }

    /** The draft format the pipeline writes (a settlement has none; it never reaches the pipeline). */
    public function responseType(): string
    {
        return $this->stage !== null ? ($this->stage->responseType() ?? 'general') : $this->case_type->responseType();
    }

    /** The stage is guidance only (the settlement): no documents, analysis, draft or credits. */
    public function guidanceOnly(): bool
    {
        return $this->stage?->guidanceOnly() ?? false;
    }

    /**
     * The whole chain, first stage first: every stage of the case this one belongs to.
     *
     * @return Collection<int, DentalCase>
     */
    public function chain(): Collection
    {
        $rootId = $this->rootId();

        return self::query()->where(fn ($q) => $q->whereKey($rootId)->orWhere('root_case_id', $rootId))
            ->orderByRaw('root_case_id IS NOT NULL')->orderBy('created_at')->orderBy('id')->get();
    }

    /**
     * Ids of this stage and the ones before it (their documents are part of this stage's file).
     *
     * @return list<string>
     */
    public function chainIdsUpToHere(): array
    {
        $ids = [];
        foreach ($this->chain() as $stage) {
            $ids[] = $stage->id;
            if ($stage->id === $this->id) {
                break;
            }
        }

        return $ids;
    }
}
