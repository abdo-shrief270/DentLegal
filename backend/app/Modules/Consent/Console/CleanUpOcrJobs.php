<?php

declare(strict_types=1);

namespace App\Modules\Consent\Console;

use App\Modules\Consent\Enums\OcrJobStatus;
use App\Modules\Consent\Models\OcrJob;
use App\Modules\Consent\Ocr\ExamSheetImages;
use App\Modules\Consent\Ocr\OcrResultCache;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

/**
 * Examination-sheet clean-up (DENTAL_CONSENT_PLAN.md §7, DC-D10), run hourly:
 *
 * - a job nobody confirmed within a day loses its image and reads `expired` (a failed job keeps `failed` and its
 *   error code, and loses its image too);
 * - a confirmed job's image kept by the retention setting is deleted once that period is over.
 *
 * It writes ids and counts only.
 */
final class CleanUpOcrJobs extends Command
{
    protected $signature = 'dc:ocr-cleanup';

    protected $description = 'Delete examination-sheet images of unconfirmed OCR jobs after a day, and of confirmed ones after the retention period';

    public function handle(ExamSheetImages $images, OcrResultCache $results): int
    {
        $expired = 0;
        $deleted = 0;
        $cutoff = now()->subHours((int) config('dentlegal.consent.ocr_unconfirmed_hours', 24));
        $stale = OcrJob::query()->where('status', '!=', OcrJobStatus::Confirmed->value)->where('created_at', '<', $cutoff)
            ->where(fn ($q) => $q->whereNotNull('image_file_id')->orWhereIn('status', [
                OcrJobStatus::Pending->value, OcrJobStatus::Processing->value, OcrJobStatus::Completed->value,
            ]));
        $stale->chunkById(200, function ($jobs) use ($images, $results, &$expired, &$deleted): void {
            foreach ($jobs as $job) {
                DB::transaction(function () use ($job, $images, $results, &$expired, &$deleted): void {
                    /** @var OcrJob $job */
                    $job = OcrJob::query()->lockForUpdate()->findOrFail($job->id);
                    if ($job->status === OcrJobStatus::Confirmed) {
                        return;
                    }
                    $results->forget($job->id);
                    $deleted += $images->delete($job) ? 1 : 0;
                    if (! in_array($job->status, [OcrJobStatus::Failed, OcrJobStatus::Expired], true)) {
                        $job->forceFill(['status' => OcrJobStatus::Expired])->save();
                        $expired++;
                    }
                });
            }
        });

        // With no retention (0), an image a confirmation left behind (the setting was lowered since) goes now.
        $kept = 0;
        $days = (int) config('dentlegal.consent.exam_image_retention_days', 0);
        OcrJob::query()->where('status', OcrJobStatus::Confirmed->value)->whereNotNull('image_file_id')
            ->where('completed_at', '<=', now()->subDays($days))
            ->chunkById(200, function ($jobs) use ($images, &$kept): void {
                foreach ($jobs as $job) {
                    DB::transaction(function () use ($job, $images, &$kept): void {
                        $kept += $images->delete($job) ? 1 : 0;
                    });
                }
            });

        $this->info("OCR clean-up: {$expired} jobs expired, {$deleted} unconfirmed images deleted, {$kept} retained images deleted.");

        return self::SUCCESS;
    }
}
