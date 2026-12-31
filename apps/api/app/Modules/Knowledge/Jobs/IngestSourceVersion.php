<?php

declare(strict_types=1);

namespace App\Modules\Knowledge\Jobs;

use App\Modules\Ai\AiService;
use App\Modules\Ai\AiServiceException;
use App\Modules\Knowledge\Enums\VersionStatus;
use App\Modules\Knowledge\Models\KnowledgeSourceVersion;
use App\Modules\Pipeline\Support\AiRunRecorder;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Storage;
use Throwable;

/**
 * Ingestion of one source version by ai-svc (/v1/kb/ingest, PROJECT1_PLAN.md §5.3): uploaded → processing → review
 * (chunks written with status `review`) or failed with the reason. A 40-page source takes about two minutes.
 *
 * Pages that need a Claude transcription go through the Message Batches API (config knowledge.batch_transcription):
 * the first call returns `batch_pending` with a batch id, kept on the version; the job then checks again every
 * couple of minutes (a fresh delayed job, so waiting uses no attempts) until ai-svc has the transcriptions.
 */
final class IngestSourceVersion implements ShouldQueue
{
    use Queueable;

    public int $tries = 2;

    /** @var list<int> */
    public array $backoff = [120];

    public int $timeout = 1900;

    public function __construct(public string $versionId)
    {
        $this->onQueue('ingest')->onConnection(config('dentlegal.queues.long_connection'));
    }

    public function handle(AiService $ai, AiRunRecorder $runs): void
    {
        $version = KnowledgeSourceVersion::query()->with('source')->findOrFail($this->versionId);
        if (! in_array($version->status, [VersionStatus::Uploaded, VersionStatus::Processing], true)) {
            return;
        }
        // A first run starts from no progress; a batch re-check keeps the last stage until ai-svc writes a new one.
        $version->update(['status' => VersionStatus::Processing, 'error' => null, ...($version->transcription_batch_id === null ? ['progress' => null] : [])]);
        $pdf = Storage::disk((string) config('dentlegal.knowledge.disk'))->get((string) $version->file_key);

        $batch = (bool) config('dentlegal.knowledge.batch_transcription');
        if ($version->transcription_batch_at?->lt(now()->subHours((int) config('dentlegal.knowledge.batch_give_up_hours')))) {
            $this->markFailed('batch_timeout: the transcription batch did not finish in time');

            return;
        }

        try {
            $report = $ai->ingestSource((string) $pdf, [
                'version_id' => $version->id,
                'source_code' => $version->source->code,
                'source_title' => $version->source->title_ar,
                'version_label' => $version->version_label,
                'mode' => $version->requested_method,
                'batch' => $batch,
                'batch_id' => $batch ? $version->transcription_batch_id : null,
            ]);
        } catch (AiServiceException $e) {
            // Pages transcribed before the error were billed: they count in «تكاليف AI» like any other call.
            $runs->record($e->run, [], 'failed', $version);
            if ($e->retryable && $this->attempts() < $this->tries) {
                throw $e;
            }
            // Sources are public text, so ai-svc's explanation (e.g. each problem in a cards file) is kept for the admin.
            $this->markFailed($e->errorCode.': '.($e->detail !== '' ? $e->detail : $e->getMessage()));

            return;
        }

        if (($report['status'] ?? null) === 'batch_pending') {
            $version->update([
                'transcription_batch_id' => (string) $report['batch_id'],
                'transcription_batch_at' => $version->transcription_batch_at ?? now(),
            ]);
            self::dispatch($version->id)->delay(now()->addSeconds((int) config('dentlegal.knowledge.batch_poll_seconds')));

            return;
        }

        if (is_array($report['run'] ?? null)) {
            $runs->record($report['run'], [], 'succeeded', $version);
        }
        $method = (string) ($report['extraction_method'] ?? '');
        $version->update([
            'transcription_batch_id' => null,
            'transcription_batch_at' => null,
            'status' => VersionStatus::Review,
            'chunk_count' => (int) ($report['chunk_count'] ?? 0),
            'extraction_method' => in_array($method, ['text_layer', 'ocr', 'llm_transcription', 'cards'], true) ? $method : null,
            'ingest_report' => array_intersect_key($report, array_flip(['chunks_by_type', 'pages', 'warnings', 'preview', 'transcription', 'cards', 'test_questions'])),
        ]);
    }

    public function failed(?Throwable $e): void
    {
        $this->markFailed($e instanceof AiServiceException ? $e->errorCode : 'internal_error');
    }

    private function markFailed(string $reason): void
    {
        KnowledgeSourceVersion::query()->whereKey($this->versionId)->whereIn('status', [VersionStatus::Uploaded->value, VersionStatus::Processing->value])
            ->update(['status' => VersionStatus::Failed->value, 'error' => mb_substr($reason, 0, 4000), 'transcription_batch_id' => null,
                'transcription_batch_at' => null, 'updated_at' => now()]);
    }
}
