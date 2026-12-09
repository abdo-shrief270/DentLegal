<?php

declare(strict_types=1);

namespace App\Modules\Admin\Models;

use Illuminate\Database\Eloquent\Concerns\HasUuids;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Carbon;

/**
 * A load test started from the dashboard (loadtest:consultations against the scratch database).
 *
 * @property string $id
 * @property string $status queued | running | succeeded | failed
 * @property array{dentists: int, workers: int, requests: int, credits: int} $params
 * @property array<string, int|float|null>|null $summary
 * @property list<array{name: string, pass: bool}>|null $checks
 * @property bool|null $passed
 * @property string|null $output
 * @property string|null $error
 * @property string|null $started_by
 * @property Carbon|null $started_at
 * @property Carbon|null $finished_at
 * @property Carbon $created_at
 */
class LoadTestRun extends Model
{
    use HasUuids;

    protected $guarded = ['id'];

    protected function casts(): array
    {
        return ['params' => 'array', 'summary' => 'array', 'checks' => 'array', 'passed' => 'boolean', 'started_at' => 'datetime', 'finished_at' => 'datetime'];
    }
}
