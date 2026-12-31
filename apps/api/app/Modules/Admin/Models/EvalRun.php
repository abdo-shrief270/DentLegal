<?php

declare(strict_types=1);

namespace App\Modules\Admin\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Carbon;

/**
 * An eval run started from the dashboard (ai-svc /v1/eval/run). Synthetic datasets only.
 *
 * @property string $id
 * @property string|null $batch_id runs started together, one after another
 * @property int|null $batch_position
 * @property string $dataset
 * @property string $route
 * @property string|null $model
 * @property string|null $effort
 * @property int|null $item_limit
 * @property string|null $estimated_cost_usd
 * @property string|null $max_cost_usd
 * @property string $status waiting (its batch's turn hasn't come) | queued | running | succeeded | failed | canceled
 * @property int $items_total
 * @property int $items_done
 * @property int|null $passed
 * @property int|null $skipped
 * @property string $cost_usd
 * @property bool $verified
 * @property array<string, mixed>|null $summary
 * @property list<array<string, mixed>>|null $items
 * @property list<string>|null $notes
 * @property string|null $report
 * @property string|null $error
 * @property string|null $started_by
 * @property Carbon|null $started_at
 * @property Carbon|null $finished_at
 * @property Carbon $created_at
 */
class EvalRun extends Model
{
    use HasUuids;

    /** Routes that call Claude: they need an approved cost cap. */
    public const PAID_ROUTES = ['consult', 'case'];

    protected $guarded = ['id'];

    protected function casts(): array
    {
        return [
            'summary' => 'array', 'items' => 'array', 'notes' => 'array', 'verified' => 'boolean',
            'started_at' => 'datetime', 'finished_at' => 'datetime',
        ];
    }

    /** Statuses that keep a new run from starting: a batch's waiting runs hold their place. */
    public const BUSY = ['waiting', 'queued', 'running'];

    public function active(): bool
    {
        return in_array($this->status, ['queued', 'running'], true);
    }
}
