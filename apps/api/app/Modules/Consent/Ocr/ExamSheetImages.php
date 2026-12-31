<?php

declare(strict_types=1);

namespace App\Modules\Consent\Ocr;

use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\OcrJob;
use App\Modules\Documents\DocumentVault;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\URL;
use Illuminate\Support\Str;

/**
 * Examination-sheet images in the consent vault: `consent_files` rows of kind `exam_sheet` with no consent. Once the
 * reading is confirmed the row gets its patient (the one update the insert-only trigger allows), and a consent created
 * from that reading links to it (docs/dental-consent-api.md §9.4). Unconfirmed sheets can be deleted (the trigger lets
 * this kind go); a sheet a consent links to never is.
 */
final class ExamSheetImages
{
    /** Like the logo links: 5 minutes, and the signature is the only check. */
    public const URL_TTL_MINUTES = 5;

    public function __construct(private readonly DocumentVault $vault) {}

    /**
     * Days a confirmed sheet is kept: null keeps it for good (the default, §9.4), 0 deletes it on confirmation.
     */
    public static function retentionDays(): ?int
    {
        $days = config('dentlegal.consent.exam_image_retention_days');

        return is_numeric($days) ? max(0, (int) $days) : null;
    }

    public static function url(ConsentFile $file): string
    {
        return URL::temporarySignedRoute('dc.exam-sheets.file', now()->addMinutes(self::URL_TTL_MINUTES), ['file' => $file->id]);
    }

    /** Gives the job's sheet its patient. False when the job has no sheet any more. */
    public function linkToPatient(OcrJob $job, string $patientId): bool
    {
        if ($job->image_file_id === null) {
            return false;
        }

        return ConsentFile::query()->whereKey($job->image_file_id)->where('kind', ConsentFileKind::ExamSheet->value)
            ->whereNull('patient_id')->update(['patient_id' => $patientId]) === 1;
    }

    /** Whether a consent record links to this sheet, which then stays with it. */
    public static function linkedToConsent(string $fileId): bool
    {
        return DB::table('consent_records')->where('exam_sheet_file_id', $fileId)->exists();
    }

    /** Call inside a transaction: a rollback removes the encrypted blob again. */
    public function store(string $clinicId, string $createdBy, string $jpeg): ConsentFile
    {
        $id = (string) Str::uuid7();
        // The file id is bound into the ciphertext, so it is set here, not by HasUuids.
        $stored = $this->vault->store($id, $jpeg, 'consent');
        DB::afterRollBack(fn () => $this->vault->delete($stored['storage_key']));
        $file = (new ConsentFile)->forceFill([
            'id' => $id, 'consent_id' => null, 'clinic_id' => $clinicId, 'kind' => ConsentFileKind::ExamSheet,
            'mime' => 'image/jpeg', 'size_bytes' => strlen($jpeg), 'sha256' => hash('sha256', $jpeg),
            'created_by' => $createdBy, ...$stored,
        ]);
        $file->save();

        return $file;
    }

    public function read(ConsentFile $file): string
    {
        return $this->vault->read($file->id, $file->storage_key, $file->wrapped_key);
    }

    /**
     * Deletes the job's image row now and its blob once the surrounding transaction commits. True if there was one.
     * A sheet a consent links to is kept (false), and so stays on the job.
     */
    public function delete(OcrJob $job): bool
    {
        $file = $job->image_file_id === null ? null
            : ConsentFile::query()->whereKey($job->image_file_id)->where('kind', ConsentFileKind::ExamSheet->value)->first();
        if ($file !== null && self::linkedToConsent($file->id)) {
            return false;
        }
        $job->forceFill(['image_file_id' => null])->save();
        if ($file === null) {
            return false;
        }
        $storageKey = $file->storage_key;
        $file->delete();
        DB::afterCommit(fn () => $this->vault->delete($storageKey));

        return true;
    }
}
