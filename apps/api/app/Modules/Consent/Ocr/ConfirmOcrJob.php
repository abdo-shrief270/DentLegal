<?php

declare(strict_types=1);

namespace App\Modules\Consent\Ocr;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\OcrJobStatus;
use App\Modules\Consent\Models\OcrJob;
use App\Modules\Consent\Patients\PatientDirectory;
use App\Support\Api\ApiException;
use Illuminate\Support\Facades\DB;

/**
 * POST /dc/ocr/jobs/{job}/confirm: the user has confirmed (and created or linked) the patient. Records which fields
 * they corrected, purges the cached values and keeps the sheet with the patient (docs/dental-consent-api.md §9.4),
 * unless the retention setting is 0, which deletes it now.
 *
 * A job whose cached values already expired can still be confirmed: the app holds what the user reviewed, and the
 * confirmation only records corrections and cleans up. A job still being read, or one that failed, cannot.
 */
final class ConfirmOcrJob
{
    public function __construct(
        private readonly ExamSheetImages $images,
        private readonly OcrResultCache $results,
        private readonly AuditLogger $audit,
    ) {}

    /** @param list<string> $correctedFields */
    public function __invoke(OcrJobs $jobs, string $jobId, string $patientId, array $correctedFields): OcrJob
    {
        return DB::transaction(function () use ($jobs, $jobId, $patientId, $correctedFields): OcrJob {
            $job = $jobs->findOrFail($jobId, lock: true);
            if ($job->status === OcrJobStatus::Confirmed) {
                throw new ApiException(409, 'ocr_job_confirmed', 'تم تأكيد هذه القراءة من قبل.');
            }
            if (! in_array($job->status, [OcrJobStatus::Completed, OcrJobStatus::Expired], true)) {
                throw new ApiException(409, 'ocr_job_not_ready', 'لم تكتمل قراءة هذه الصورة.', ['status' => $job->status->value]);
            }
            $patient = PatientDirectory::for($jobs->scope)->query()->whereKey($patientId)->first(['patients.id']);
            if ($patient === null) {
                throw new ApiException(404, 'not_found', 'العنصر المطلوب غير موجود.');
            }

            $job->forceFill([
                'status' => OcrJobStatus::Confirmed, 'corrected_fields' => $correctedFields, 'completed_at' => now(),
                'patient_id' => $patient->id,
            ])->save();
            $this->results->forget($job->id);
            // Kept with the patient unless the retention setting is 0 (§9.4).
            $deleted = ExamSheetImages::retentionDays() === 0 && $this->images->delete($job);
            $linked = ! $deleted && $this->images->linkToPatient($job, $patient->id);

            // No consent exists yet, so the confirmation is audited here; the consent created from this reading records
            // `patient_data_confirmed` and `exam_sheet_linked` in its own chain. Field names only, never a value.
            $this->audit->record('dc.ocr.confirmed', $jobs->scope->user, $job, [
                'clinic_id' => $job->clinic_id, 'doctor_id' => $job->doctor_id, 'patient_id' => $patient->id,
                'corrected_fields' => $correctedFields, 'image_deleted' => $deleted, 'image_linked' => $linked,
                'file_id' => $linked ? $job->image_file_id : null,
            ]);

            return $job;
        });
    }
}
