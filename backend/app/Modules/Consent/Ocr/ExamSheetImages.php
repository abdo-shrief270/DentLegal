<?php

declare(strict_types=1);

namespace App\Modules\Consent\Ocr;

use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\OcrJob;
use App\Modules\Documents\DocumentVault;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * Examination-sheet images in the consent vault: `consent_files` rows of kind `exam_sheet` with no consent. They are
 * not evidence, so unlike every other consent file they can be deleted (the insert-only trigger lets this kind go).
 */
final class ExamSheetImages
{
    public function __construct(private readonly DocumentVault $vault) {}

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

    /** Deletes the job's image row now and its blob once the surrounding transaction commits. True if there was one. */
    public function delete(OcrJob $job): bool
    {
        $file = $job->image_file_id === null ? null
            : ConsentFile::query()->whereKey($job->image_file_id)->where('kind', ConsentFileKind::ExamSheet->value)->first();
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
