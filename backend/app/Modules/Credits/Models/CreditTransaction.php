<?php

declare(strict_types=1);

namespace App\Modules\Credits\Models;

use App\Modules\Credits\Support\Credits;
use App\Modules\Identity\Models\User;
use App\Modules\Pipeline\Models\AiRun;
use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Database\Eloquent\Relations\BelongsTo;
use Illuminate\Database\Eloquent\Relations\HasMany;
use Illuminate\Support\Carbon;

/**
 * One line of a dentist's credit history: an allowance change, an add-on grant, or the usage of one AI request
 * (with its calls in ai_runs). Usage lines are written even when nothing was charged (`waived`).
 *
 * @property string $id
 * @property string $user_id
 * @property string $type
 * @property int $allowance_delta_micros
 * @property int $addon_delta_micros
 * @property int $balance_after_micros
 * @property string|null $operation
 * @property int|null $cost_micros
 * @property bool $waived
 * @property string|null $outcome
 * @property string|null $subject_type
 * @property string|null $subject_id
 * @property string|null $case_id
 * @property string|null $addon_pack_id
 * @property string|null $pack_name
 * @property string|null $price_sar
 * @property string|null $note
 * @property string|null $actor_id
 * @property Carbon $created_at
 */
class CreditTransaction extends Model
{
    use HasUuids;

    public const UPDATED_AT = null;

    protected $guarded = ['id'];

    protected function casts(): array
    {
        return [
            'allowance_delta_micros' => 'integer', 'addon_delta_micros' => 'integer', 'balance_after_micros' => 'integer',
            'cost_micros' => 'integer', 'waived' => 'boolean',
        ];
    }

    /** @return HasMany<AiRun, $this> */
    public function runs(): HasMany
    {
        return $this->hasMany(AiRun::class, 'credit_transaction_id')->orderBy('id');
    }

    /** @return BelongsTo<User, $this> */
    public function actor(): BelongsTo
    {
        return $this->belongsTo(User::class, 'actor_id');
    }

    /**
     * @param  bool  $forAdmin  admins also see who made a grant and the reference price
     * @return array<string, mixed>
     */
    public function toApi(bool $forAdmin = false): array
    {
        $row = [
            'id' => $this->id,
            'type' => $this->type,
            'created_at' => $this->created_at->toIso8601ZuluString(),
            'amount' => Credits::fromMicros($this->allowance_delta_micros + $this->addon_delta_micros),
            'from_allowance' => Credits::fromMicros(-$this->allowance_delta_micros),
            'from_addons' => Credits::fromMicros(-$this->addon_delta_micros),
            'balance_after' => Credits::fromMicros($this->balance_after_micros),
            'note' => $this->note,
        ];
        if ($this->type === 'usage') {
            $runs = $this->relationLoaded('runs') ? $this->runs : $this->runs()->get();
            $row += [
                'operation' => $this->operation,
                'outcome' => $this->outcome,
                'waived' => $this->waived,
                'cost' => Credits::fromMicros((int) $this->cost_micros),
                'cost_usd' => round((int) $this->cost_micros / 1_000_000, 6),
                'case_id' => $this->case_id,
                'consultation_message_id' => $this->subject_type === 'ConsultationMessage' ? $this->subject_id : null,
                'tokens' => [
                    'input' => (int) $runs->sum('input_tokens'),
                    'output' => (int) $runs->sum('output_tokens'),
                    'cache_read' => (int) $runs->sum('cache_read_tokens'),
                    'cache_write' => (int) $runs->sum('cache_write_tokens'),
                ],
                'calls' => $runs->map(fn (AiRun $r): array => [
                    'run_type' => $r->run_type,
                    'status' => $r->status,
                    'input_tokens' => (int) $r->input_tokens,
                    'output_tokens' => (int) $r->output_tokens,
                    'cache_read_tokens' => (int) $r->cache_read_tokens,
                    'cache_write_tokens' => (int) $r->cache_write_tokens,
                    'cost_usd' => round((float) $r->cost_usd, 6),
                    'cost' => Credits::fromMicros(Credits::usdToMicros((float) $r->cost_usd)),
                    'created_at' => $r->created_at?->toIso8601ZuluString(),
                ])->values()->all(),
            ];
        }
        if ($this->type === 'addon') {
            $row['pack_name'] = $this->pack_name;
        }
        if ($forAdmin && $this->type !== 'usage') {
            $row['price_sar'] = $this->price_sar !== null ? (float) $this->price_sar : null;
            $row['actor'] = $this->actor?->name;
        }

        return $row;
    }
}
