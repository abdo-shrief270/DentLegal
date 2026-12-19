<?php

declare(strict_types=1);

namespace App\Modules\Consent\Console;

use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Finalization\ConsentFileStore;
use App\Modules\Consent\Finalization\FinalizeConsent;
use App\Modules\Consent\Models\ConsentFile;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;

/**
 * What a finalisation left behind (docs/dental-consent-api.md §12.1), run daily:
 *
 * - a `final_pdf`, `json_export` or `logo_snapshot` that no record or snapshot references (the pipeline stored it,
 *   then failed before Transaction 2 committed), once it is older than the grace period, so a finalisation still
 *   running is never touched; the database allows exactly this deletion and nothing else;
 * - the temporary signature of a record that is signed anyway (its deletion after commit failed).
 *
 * It writes ids and counts only.
 */
final class PruneOrphanFiles extends Command
{
    protected $signature = 'dc:files:prune-orphans {--older-than=60 : Minutes a stored file must have existed}';

    protected $description = 'Delete consent files a failed finalisation left behind, and signature images of signed consents';

    public function handle(ConsentFileStore $files, FinalizeConsent $finalize): int
    {
        $cutoff = now()->subMinutes(max(0, (int) $this->option('older-than')));
        $orphans = ConsentFile::query()
            ->whereIn('kind', [ConsentFileKind::FinalPdf->value, ConsentFileKind::JsonExport->value, ConsentFileKind::LogoSnapshot->value])
            ->where('created_at', '<', $cutoff)
            ->whereNotExists(fn ($q) => $q->from('consent_records')->whereColumn('consent_records.pdf_file_id', 'consent_files.id'))
            ->whereNotExists(fn ($q) => $q->from('consent_snapshots')
                ->where(fn ($w) => $w->whereColumn('consent_snapshots.logo_file_id', 'consent_files.id')->orWhereColumn('consent_snapshots.json_file_id', 'consent_files.id')));

        $pruned = 0;
        $orphans->chunkById(200, function ($chunk) use ($files, &$pruned): void {
            foreach ($chunk as $file) {
                /** @var ConsentFile $file */
                $storageKey = $file->storage_key;
                DB::transaction(function () use ($file, $files, $storageKey, &$pruned): void {
                    $file->delete();
                    DB::afterCommit(fn () => $files->deleteBlob($storageKey));
                    $pruned++;
                });
            }
        });

        $signatures = 0;
        ConsentFile::query()->where('kind', ConsentFileKind::Signature->value)
            ->whereExists(fn ($q) => $q->from('consent_records')->whereColumn('consent_records.id', 'consent_files.consent_id')->whereNotNull('consent_records.signed_at'))
            ->chunkById(200, function ($chunk) use ($finalize, &$signatures): void {
                foreach ($chunk as $file) {
                    /** @var ConsentFile $file */
                    $signatures += $finalize->deleteSignature((string) $file->consent_id, $file->id, null) ? 1 : 0;
                }
            });

        $this->info("Orphan files deleted: {$pruned}; leftover signature images deleted: {$signatures}.");

        return self::SUCCESS;
    }
}
