<?php

declare(strict_types=1);

namespace App\Modules\Admin\Jobs;

use App\Modules\Admin\Models\EvalCandidate;
use App\Modules\Admin\Models\EvalRun;
use App\Modules\Ai\AiService;
use App\Modules\Ai\AiServiceException;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\DB;
use Throwable;

/**
 * Runs one eval in ai-svc (/v1/eval/run) and keeps the result on the eval_runs row, with progress while it runs.
 * A run that belongs to a batch starts the batch's next waiting run when it ends.
 * Never retried: a second attempt would spend the money again. What a run spent on Claude goes into ai_runs
 * (run_type `eval`), so it shows on «تكاليف الذكاء الاصطناعي» and counts toward the daily spend alert.
 */
final class RunEval implements ShouldQueue
{
    use Queueable;

    public int $tries = 1;

    public int $timeout = 1900;

    public function __construct(public string $runId)
    {
        // The ingest queue: rare, long jobs, one at a time.
        $this->onQueue('ingest')->onConnection(config('dentlegal.queues.long_connection'));
    }

    public function handle(AiService $ai): void
    {
        $run = EvalRun::query()->findOrFail($this->runId);
        if ($run->status !== 'queued') {
            return;
        }
        $run->update(['status' => 'running', 'started_at' => now()]);

        $saved = 0.0;
        $spent = 0.0;
        try {
            $result = $ai->runEval($this->payload($run), function (int $done, int $total, float $cost) use ($run, &$saved, &$spent): void {
                $spent = $cost;
                // A row update every few items is plenty for the progress bar.
                if ($done === 0 || $done === $total || microtime(true) - $saved >= 2) {
                    $run->update(['items_done' => $done, 'items_total' => $total, 'cost_usd' => $cost]);
                    $saved = microtime(true);
                }
            });
        } catch (AiServiceException $e) {
            $this->finish($run, ['status' => 'failed', 'error' => "{$e->errorCode}: {$e->getMessage()}", 'cost_usd' => $spent]);

            return;
        }

        /** @var array<string, mixed> $summary */
        $summary = (array) ($result['summary'] ?? []);
        $this->finish($run, [
            'status' => 'succeeded',
            'summary' => $summary,
            'items' => array_values((array) ($result['items'] ?? [])),
            'notes' => array_values((array) ($result['notes'] ?? [])),
            'report' => (string) ($result['report'] ?? ''),
            'verified' => (bool) ($result['verified'] ?? false),
            'items_total' => (int) ($summary['items'] ?? $run->items_total),
            'items_done' => (int) ($summary['items'] ?? $run->items_total),
            'passed' => (int) ($summary['passed'] ?? 0),
            'skipped' => (int) ($summary['skipped'] ?? 0),
            'cost_usd' => (float) ($summary['cost_usd'] ?? $spent),
        ]);
    }

    /** A timeout or a crash: the row must not stay «running» (it would block the next run). */
    public function failed(?Throwable $e): void
    {
        $run = EvalRun::query()->find($this->runId);
        if ($run?->active()) {
            $this->finish($run, ['status' => 'failed', 'error' => 'job_failed: '.($e ? class_basename($e) : 'unknown')]);
        }
    }

    /** @return array<string, mixed> */
    private function payload(EvalRun $run): array
    {
        $payload = ['route' => $run->route, 'limit' => $run->item_limit];
        if ($run->dataset === 'feedback') {
            $payload['name'] = 'feedback';
            $payload['items'] = EvalCandidate::query()->orderBy('created_at')->get()->values()->map(fn (EvalCandidate $c, int $i): array => [
                'id' => sprintf('f%02d', $i + 1), 'question' => $c->question, 'answerable' => $c->answerable,
                'gold' => $c->gold, 'topic' => $c->topic === '' ? 'feedback' : $c->topic,
            ])->all();
        } else {
            $payload['set'] = $run->dataset;
        }
        if (in_array($run->route, EvalRun::PAID_ROUTES, true)) {
            $payload['llm'] = ['model' => $run->model, 'effort' => $run->effort];
            $payload['max_cost_usd'] = (float) $run->max_cost_usd;
        }

        return $payload;
    }

    /** @param  array<string, mixed>  $attributes */
    private function finish(EvalRun $run, array $attributes): void
    {
        $this->record($run, $attributes);
        self::startNext($run);
    }

    /** The next waiting run of the same batch, whatever this one's outcome: one failed setting doesn't stop the others. */
    public static function startNext(EvalRun $run): void
    {
        if ($run->batch_id === null) {
            return;
        }
        $next = EvalRun::query()->where('batch_id', $run->batch_id)->where('status', 'waiting')->orderBy('batch_position')->first();
        if ($next !== null && EvalRun::query()->whereKey($next->id)->where('status', 'waiting')->update(['status' => 'queued']) === 1) {
            self::dispatch($next->id);
        }
    }

    /** @param  array<string, mixed>  $attributes */
    private function record(EvalRun $run, array $attributes): void
    {
        DB::transaction(function () use ($run, $attributes): void {
            $run->update([...$attributes, 'finished_at' => now()]);
            if ((float) $run->cost_usd > 0) {
                DB::table('ai_runs')->insert([
                    'run_type' => 'eval', 'subject_type' => 'EvalRun', 'subject_id' => $run->id, 'status' => $run->status,
                    'model_requested' => $run->model, 'model_served' => $run->model, 'effort' => $run->effort,
                    'cost_usd' => $run->cost_usd, 'user_id' => null, 'created_at' => now(),
                ]);
            }
        });
    }
}
