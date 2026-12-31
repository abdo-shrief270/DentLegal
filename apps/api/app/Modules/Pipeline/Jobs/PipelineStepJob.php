<?php

declare(strict_types=1);

namespace App\Modules\Pipeline\Jobs;

use App\Modules\Ai\AiServiceException;
use App\Modules\Credits\Models\CreditHold;
use App\Modules\Credits\Support\AiCharges;
use App\Modules\Pipeline\Actions\MarkPipelineFailed;
use App\Modules\Pipeline\Models\AiRun;
use App\Modules\Pipeline\Models\PipelineJob;
use App\Modules\Pipeline\PipelineFailure;
use Illuminate\Bus\Batchable;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Foundation\Queue\Queueable;
use Throwable;

/**
 * Base for the pipeline steps (PROJECT1_PLAN.md §4.4, §5.12). Retryable ai-svc failures (overload, network) are
 * retried with backoff; anything else fails the run at once. The chain's catch marks the run and the case failed.
 */
abstract class PipelineStepJob implements ShouldQueue
{
    use Batchable, Queueable;

    public int $tries = 3;

    /** @var list<int> */
    public array $backoff = [60, 120];

    public int $timeout = 900;

    public function __construct(public string $pipelineJobId)
    {
        $this->onQueue('ai')->onConnection(config('dentlegal.queues.long_connection'));
    }

    public function handle(): void
    {
        $job = PipelineJob::query()->with('case.dentist.dentistProfile')->findOrFail($this->pipelineJobId);
        if ($job->status === 'failed') {
            return;
        }
        try {
            $this->run($job);
        } catch (AiServiceException $e) {
            // Calls made before the error are recorded (not charged), whether or not the step is retried.
            $this->recordFailedRun($job, $e->run);
            if ($e->retryable && $this->attempts() < $this->tries) {
                throw $e;
            }
            $this->giveUp(new PipelineFailure($e->errorCode, $e->getMessage()));
        } catch (PipelineFailure $e) {
            $this->giveUp($e);
        }
    }

    abstract protected function run(PipelineJob $job): void;

    /** The credit-history operation of this step's AI calls (analysis, draft), or null when it makes none. */
    protected function operation(): ?string
    {
        return null;
    }

    /**
     * Records an ai-svc run and its usage line for the case's dentist: charged when `$charge`, otherwise only recorded.
     *
     * @param  array<string, mixed>  $run
     * @param  list<array<string, mixed>>  $sources
     */
    protected function recordRun(PipelineJob $job, array $run, array $sources, string $status, ?Model $subject, bool $charge): ?AiRun
    {
        return app(AiCharges::class)->record(
            CreditHold::forSubject($job), $job->case->dentist_id, $run, $sources, $status, $subject, (string) $this->operation(), $charge, $job->case, $job->case_id,
        );
    }

    /** @param  array<string, mixed>  $run  calls ai-svc made before failing: their cost is recorded, not charged */
    private function recordFailedRun(PipelineJob $job, array $run): void
    {
        if ($this->operation() !== null) {
            $this->recordRun($job, $run, [], 'failed', $job->case, false);
        }
    }

    /** Definitive failure: mark the run now (also outside a worker), then stop the chain. Marking is idempotent. */
    private function giveUp(PipelineFailure $e): void
    {
        app(MarkPipelineFailed::class)($this->pipelineJobId, $e);
        $this->fail($e);
    }

    public function failed(?Throwable $e): void
    {
        app(MarkPipelineFailed::class)($this->pipelineJobId, $e);
    }
}
