<?php

declare(strict_types=1);

namespace App\Modules\Consent\Ocr;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\OcrJobStatus;
use App\Modules\Consent\Jobs\ReadExamSheet;
use App\Modules\Consent\Models\OcrJob;
use Illuminate\Support\Facades\DB;

/**
 * POST /dc/ocr/jobs: the photo is checked and re-encoded (ExamSheetProcessor), encrypted in the vault, and a pending
 * job is queued for docgen once the row is committed.
 */
final class StartOcrJob
{
    public function __construct(
        private readonly ExamSheetProcessor $processor,
        private readonly ExamSheetImages $images,
        private readonly AuditLogger $audit,
    ) {}

    public function __invoke(OcrJobs $jobs, string $contents): OcrJob
    {
        $sheet = $this->processor->process($contents);
        $scope = $jobs->scope;

        $job = DB::transaction(function () use ($jobs, $scope, $sheet): OcrJob {
            $file = $this->images->store($jobs->clinicId(), $scope->user->id, $sheet['jpeg']);
            $job = OcrJob::query()->create([
                'clinic_id' => $jobs->clinicId(), 'doctor_id' => $scope->doctorId, 'created_by' => $scope->user->id,
                'status' => OcrJobStatus::Pending, 'image_file_id' => $file->id,
                'image_width' => $sheet['width'], 'image_height' => $sheet['height'],
            ]);
            $this->audit->record('dc.ocr.started', $scope->user, $job, [
                'clinic_id' => $job->clinic_id, 'doctor_id' => $job->doctor_id, 'file_id' => $file->id,
            ]);
            ReadExamSheet::dispatch($job->id)->afterCommit();

            return $job;
        });

        return $job->refresh();
    }
}
