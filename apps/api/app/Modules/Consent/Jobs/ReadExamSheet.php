<?php

declare(strict_types=1);

namespace App\Modules\Consent\Jobs;

use App\Modules\Consent\Docgen\DocgenClient;
use App\Modules\Consent\Docgen\DocgenException;
use App\Modules\Consent\Enums\OcrJobStatus;
use App\Modules\Consent\Models\OcrJob;
use App\Modules\Consent\Ocr\ExamSheetImages;
use App\Modules\Consent\Ocr\OcrResultCache;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Queue\Jobs\SyncJob;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * Sends an examination sheet to docgen and keeps the reading (docs/dental-consent-api.md §7, §9.3). The five values go to
 * the encrypted cache only; the job row gets the five confidences and `completed`. docgen being down is retried
 * twice with backoff, then the job is `failed` with `docgen_unavailable`; an image docgen can't use fails at once with
 * `unreadable_image`. Logs carry the job id and the error code, never a value.
 */
final class ReadExamSheet implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    /** @var list<int> */
    public array $backoff = [3, 10];

    /** Inside the consent supervisor's 60 s; docgen's OCR timeout is 40 s. */
    public int $timeout = 55;

    public function __construct(public string $ocrJobId)
    {
        $this->onQueue('consent');
    }

    public function handle(DocgenClient $docgen, ExamSheetImages $images, OcrResultCache $results): void
    {
        $job = OcrJob::query()->with('image')->find($this->ocrJobId);
        // Gone, or already expired or confirmed by the time a worker picked it up.
        if ($job === null || ! $job->status->isRunning()) {
            return;
        }
        if ($job->image === null) {
            $this->markFailed($job, DocgenException::UNREADABLE_IMAGE);

            return;
        }
        $job->forceFill(['status' => OcrJobStatus::Processing, 'error_code' => null])->save();

        try {
            $fields = $docgen->ocrFields($images->read($job->image));
        } catch (DocgenException $e) {
            if ($e->retryable && ! $this->isFinalAttempt()) {
                Log::info('dc.ocr.retry', ['ocr_job_id' => $job->id, 'attempt' => $this->attempts(), 'error_code' => $e->errorCode]);
                $this->release($this->backoff[$this->attempts() - 1] ?? end($this->backoff));

                return;
            }
            $this->markFailed($job, $e->errorCode);

            return;
        }

        $results->put($job->id, $fields);
        $job->forceFill(['status' => OcrJobStatus::Completed, 'field_confidences' => $fields->confidences()])->save();
    }

    /** Anything unexpected (the vault, the database) after the last attempt. */
    public function failed(?Throwable $e): void
    {
        $job = OcrJob::query()->find($this->ocrJobId);
        if ($job !== null && $job->status->isRunning()) {
            $this->markFailed($job, DocgenException::UNAVAILABLE);
        }
    }

    /** Run without a queue, or synchronously, there is no later attempt to wait for. */
    private function isFinalAttempt(): bool
    {
        return $this->job === null || $this->job instanceof SyncJob || $this->attempts() >= $this->tries;
    }

    private function markFailed(OcrJob $job, string $errorCode): void
    {
        $job->forceFill(['status' => OcrJobStatus::Failed, 'error_code' => $errorCode])->save();
        Log::warning('dc.ocr.failed', ['ocr_job_id' => $job->id, 'error_code' => $errorCode]);
    }
}
