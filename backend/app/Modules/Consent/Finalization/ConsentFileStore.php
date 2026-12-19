<?php

declare(strict_types=1);

namespace App\Modules\Consent\Finalization;

use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Documents\DocumentVault;
use Illuminate\Support\Str;

/**
 * A consent's evidence files in the document vault (DENTAL_CONSENT_PLAN.md §8.5): one `consent_files` row per object,
 * the bytes encrypted under a key bound to the row's id. Rows are insert-only; see ConsentFileStore::store.
 */
class ConsentFileStore
{
    public function __construct(private readonly DocumentVault $vault) {}

    /**
     * Encrypts the bytes into the vault and inserts the row, outside any transaction of the caller's choosing: a row
     * nobody references later (a finalisation that failed after this) is an orphan for `dc:files:prune-orphans`.
     */
    public function store(ConsentRecord $consent, ConsentFileKind $kind, string $mime, string $bytes, string $createdBy): ConsentFile
    {
        $id = (string) Str::uuid7();
        // The file id is bound into the ciphertext, so it is set here, not by HasUuids.
        $stored = $this->vault->store($id, $bytes, 'consent');
        $file = (new ConsentFile)->forceFill([
            'id' => $id, 'consent_id' => $consent->id, 'clinic_id' => $consent->clinic_id, 'kind' => $kind,
            'mime' => $mime, 'size_bytes' => strlen($bytes), 'sha256' => hash('sha256', $bytes), 'created_by' => $createdBy, ...$stored,
        ]);
        try {
            $file->save();
        } catch (\Throwable $e) {
            $this->vault->delete($stored['storage_key']);
            throw $e;
        }

        return $file;
    }

    /** The decrypted bytes, as stored. */
    public function read(ConsentFile $file): string
    {
        return $this->vault->read($file->id, $file->storage_key, $file->wrapped_key);
    }

    public function deleteBlob(string $storageKey): void
    {
        $this->vault->delete($storageKey);
    }
}
