<?php

declare(strict_types=1);

namespace App\Modules\Consent\Finalization;

use App\Modules\Consent\Docgen\DocgenClient;
use App\Modules\Consent\Docgen\DocgenException;
use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Enums\ConsentKind;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\SignatoryRole;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentSignatory;
use App\Modules\Consent\Models\ConsentSnapshot;
use App\Modules\Consent\Models\ConsentWitness;
use App\Modules\Consent\Models\TemplateVersion;
use App\Modules\Consent\Records\ConsentDirectory;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Consent\Records\DocumentHash;
use App\Modules\Consent\Records\PreviewConsent;
use App\Modules\Consent\Signing\SigningSessionPresenter;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use Carbon\CarbonImmutable;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Log;
use Throwable;

/**
 * `POST /dc/consents/{consent}/finalize` (docs/dental-consent-api.md §12.1, plan §8.3), in three parts:
 *
 * 1. **Transaction 1** locks the record and checks every precondition, reading the snapshot under the same lock.
 * 2. **The pipeline**, outside any transaction: the PDF is rendered from the snapshot by docgen, the logo snapshot,
 *    the PDF and the JSON export are stored in the vault (each row on its own), and the stored PDF is read back and
 *    hashed. Any failure here leaves the record `awaiting_doctor_finalization` with its signature; the files already
 *    stored are orphans for `dc:files:prune-orphans`.
 * 3. **Transaction 2** locks the record again, checks nothing moved meanwhile, writes the snapshot and the signed
 *    columns, the events, and the parent's `withdrawn` / `superseded` for a withdrawal or a correction.
 *
 * Only after that commit are the temporary signature images deleted, the signatory's and any witness's (event
 * `signature_image_deleted` each). If that step fails the record is still signed; the prune command deletes the
 * leftover images later.
 */
final class FinalizeConsent
{
    public function __construct(
        private readonly ConsentEvents $events,
        private readonly PreviewConsent $preview,
        private readonly ConsentFileStore $files,
        private readonly ConsentPdf $pdf,
        private readonly DocgenClient $docgen,
    ) {}

    public function __invoke(ConsentDirectory $consents, string $id, int $revisionNo, string $documentSha256, ?string $idempotencyKey): ConsentRecord
    {
        $scope = $consents->scope;
        if (! $scope->isDoctor()) {
            throw ApiException::forbidden('doctor_required', 'اعتماد الإقرار من صلاحية الطبيب فقط.');
        }
        $id = strtolower($id);
        $documentSha256 = strtolower($documentSha256);
        $keyHash = $idempotencyKey === null ? null : hash('sha256', $idempotencyKey);

        // Transaction 1: the preconditions and the snapshot, under the record's lock.
        $prepared = DB::transaction(function () use ($consents, $id, $revisionNo, $documentSha256, $keyHash): FinalSnapshot|ConsentRecord {
            $record = $consents->query()->whereKey($id)->lockForUpdate()->first() ?? throw new ModelNotFoundException;
            if ($this->isReplay($record, $revisionNo, $documentSha256, $keyHash)) {
                return $record;
            }
            $record->status->assertCanBecome(ConsentStatus::Signed);
            [$revision, $party] = $this->assertReady($record, $revisionNo, $documentSha256);

            return $this->snapshot($record, $revision, $party);
        });
        if ($prepared instanceof ConsentRecord) {
            return $consents->findOrFail($id);
        }

        $record = $consents->query()->whereKey($id)->firstOrFail();
        $finalizedAt = CarbonImmutable::now('UTC')->startOfSecond();
        $verificationCode = VerificationCode::generate();
        [$pdfFile, $jsonFile, $logoFile] = $this->pipeline($record, $scope, $prepared, $finalizedAt, $verificationCode);

        // Transaction 2: nothing moved meanwhile, then everything "signed" means, at once.
        $signatureFileIds = DB::transaction(function () use ($consents, $id, $scope, $prepared, $finalizedAt, $verificationCode, $pdfFile, $jsonFile, $logoFile, $revisionNo, $documentSha256, $keyHash): array {
            $record = $consents->query()->whereKey($id)->lockForUpdate()->firstOrFail();
            if ($this->isReplay($record, $revisionNo, $documentSha256, $keyHash)) {
                return []; // A parallel request with the same key won; this one's files are orphans.
            }
            $record->status->assertCanBecome(ConsentStatus::Signed);
            [$revision, $party] = $this->assertReady($record, $revisionNo, $documentSha256);
            if ($party->signature_sha256 !== $prepared->signatory['signature_sha256']) {
                throw new ApiException(409, 'document_changed', 'تغيّر الإقرار أثناء الاعتماد. أعد المحاولة.', ['revision_no' => $revision->revision_no]);
            }
            // A witness added or removed while the PDF was being made: the PDF no longer shows the witnesses.
            $witnesses = ConsentWitness::ofConsent($record->id)->lockForUpdate()->get();
            if ($witnesses->pluck('signature_sha256')->all() !== array_column($prepared->witnesses, 'signature_sha256')) {
                throw new ApiException(409, 'witnesses_changed', 'تغيّر الشهود أثناء الاعتماد. أعد المحاولة.');
            }

            ConsentSnapshot::query()->create([
                'consent_id' => $record->id,
                'content' => $prepared->content($verificationCode, $finalizedAt->toIso8601ZuluString()),
                'doctor' => $prepared->doctor,
                'clinic' => $prepared->clinic,
                'logo_file_id' => $logoFile?->id,
                'json_file_id' => $jsonFile->id,
                'template_versions' => $prepared->templateVersions,
            ]);
            $record->forceFill([
                'status' => ConsentStatus::Signed,
                'signed_at' => $finalizedAt,
                'finalized_by' => $scope->user->id,
                'pdf_file_id' => $pdfFile->id,
                'pdf_sha256' => $pdfFile->sha256,
                'verification_code' => $verificationCode,
            ])->save();

            $this->events->record($record, ConsentEventType::Finalised, $scope->user, $scope->role->value, array_filter([
                'revision_no' => $revision->revision_no, 'verification_code' => $verificationCode, 'idempotency_key_sha256' => $keyHash,
            ], fn (mixed $v): bool => $v !== null));
            $this->events->record($record, ConsentEventType::PdfGenerated, $scope->user, $scope->role->value, [
                'file_id' => $pdfFile->id, 'sha256' => $pdfFile->sha256, 'size_bytes' => $pdfFile->size_bytes,
                'json_file_id' => $jsonFile->id, 'logo_file_id' => $logoFile?->id,
            ]);
            $this->parentEffects($record, $scope, $finalizedAt);

            return array_values(array_filter([$party->signature_file_id, ...$witnesses->pluck('signature_file_id')->all()]));
        });

        foreach ($signatureFileIds as $signatureFileId) {
            $this->deleteSignature($record->id, $signatureFileId, $scope);
        }

        return $consents->findOrFail($id);
    }

    /**
     * Deletes a temporary signature of a signed record (the signatory's or a witness's), now that the stored PDF holds
     * it: the signatory or witness drops its link, the row goes, then (after commit) the encrypted blob. The hash stays
     * in `consent_signature_hashes`.
     */
    public function deleteSignature(string $consentId, string $fileId, ?ConsentScope $scope): bool
    {
        try {
            DB::transaction(function () use ($consentId, $fileId, $scope): void {
                DB::table('consent_records')->where('id', $consentId)->lockForUpdate()->value('id');
                $file = ConsentFile::query()->whereKey($fileId)->where('kind', ConsentFileKind::Signature->value)->lockForUpdate()->firstOrFail();
                ConsentSignatory::query()->where('consent_id', $consentId)->where('signature_file_id', $fileId)->get()
                    ->each(fn (ConsentSignatory $s) => $s->forceFill(['signature_file_id' => null])->save());
                ConsentWitness::query()->where('consent_id', $consentId)->where('signature_file_id', $fileId)->get()
                    ->each(fn (ConsentWitness $w) => $w->forceFill(['signature_file_id' => null])->save());
                $storageKey = $file->storage_key;
                $file->delete();
                $this->events->record($consentId, ConsentEventType::SignatureImageDeleted, $scope?->user, $scope?->role->value ?? 'system', ['file_id' => $fileId]);
                DB::afterCommit(fn () => $this->files->deleteBlob($storageKey));
            });

            return true;
        } catch (Throwable $e) {
            // The record is signed either way; `dc:files:prune-orphans` retries the deletion.
            Log::warning('dc.finalize.signature_delete_failed', ['consent_id' => $consentId, 'file_id' => $fileId, 'error' => $e::class]);

            return false;
        }
    }

    /**
     * A finalisation sent again with the same `Idempotency-Key` after it succeeded (the answer was lost): the signed
     * record, unchanged. Without the key, or with another one, a signed record is a 409 `invalid_transition`.
     */
    private function isReplay(ConsentRecord $record, int $revisionNo, string $documentSha256, ?string $keyHash): bool
    {
        if ($keyHash === null || $record->status !== ConsentStatus::Signed) {
            return false;
        }
        $finalized = ConsentEvent::query()->where('consent_id', $record->id)->where('event', ConsentEventType::Finalised->value)->first();
        $party = $this->signingParty($record);

        return ($finalized?->metadata['idempotency_key_sha256'] ?? null) === $keyHash
            && $party?->confirmed_revision_no === $revisionNo && $party->document_sha256 === $documentSha256;
    }

    /**
     * The preconditions of §12.1 other than the status, in this order: a confirmed signing party with its stored
     * signature; the body's revision is the current one and the confirmed one; that revision was previewed; the hash
     * is the confirmed one and the document still hashes to it; a planned GA record is signed.
     *
     * @return array{0: ConsentCustomization, 1: ConsentSignatory}
     */
    private function assertReady(ConsentRecord $record, int $revisionNo, string $documentSha256): array
    {
        $revision = ConsentCustomization::query()->where('consent_id', $record->id)->where('is_current', true)->firstOrFail();
        $party = $this->signingParty($record, lock: true);
        if ($party === null || $party->confirmed_at === null) {
            throw new ApiException(409, 'confirmation_required', 'لم يؤكّد الموقّع موافقته بعد.');
        }
        if ($party->signature_file_id === null) {
            throw new ApiException(409, 'signature_required', 'لا يوجد توقيع محفوظ لهذا الإقرار. أعد جلسة التوقيع.');
        }
        if ($revisionNo !== $revision->revision_no || $party->confirmed_revision_no !== $revision->revision_no) {
            throw new ApiException(409, 'revision_conflict', 'تغيّر نص الإقرار. أعد فتحه لعرض النص الحالي.', ['current_revision_no' => $revision->revision_no]);
        }
        $previewed = ConsentEvent::query()->where('consent_id', $record->id)->where('event', ConsentEventType::PreviewOpened->value)
            ->whereRaw("(metadata->>'revision_no')::int = ?", [$revision->revision_no])->exists();
        if (! $previewed) {
            throw new ApiException(409, 'preview_required', 'لم تُفتح معاينة النص الذي وُقّع.', ['revision_no' => $revision->revision_no]);
        }
        if (! hash_equals((string) $party->document_sha256, $documentSha256)
            || ! hash_equals((string) $party->document_sha256, DocumentHash::of($this->preview->document($record, $revision)))) {
            throw new ApiException(409, 'document_changed', 'تغيّر محتوى الإقرار عمّا وافق عليه الموقّع. أعِده إلى حالة المسودة وأعد جلسة التوقيع.', ['revision_no' => $revision->revision_no]);
        }
        if ($record->kind === ConsentKind::Treatment && $record->episode()->value('ga_planned')) {
            $ga = ConsentRecord::query()->where('parent_id', $record->id)->where('kind', ConsentKind::Ga->value)->first(['id', 'status']);
            if ($ga === null || $ga->status !== ConsentStatus::Signed) {
                throw new ApiException(409, 'ga_not_signed', 'اعتمد إقرار التخدير العام المرتبط أولًا.', ['ga_consent_id' => $ga?->id]);
            }
        }

        return [$revision, $party];
    }

    private function signingParty(ConsentRecord $record, bool $lock = false): ?ConsentSignatory
    {
        return ConsentSignatory::query()->where('consent_id', $record->id)->where('role', '!=', SignatoryRole::Doctor->value)
            ->when($lock, fn ($q) => $q->lockForUpdate())->first();
    }

    private function snapshot(ConsentRecord $record, ConsentCustomization $revision, ConsentSignatory $party): FinalSnapshot
    {
        $document = $this->preview->document($record, $revision);
        if (is_array($document['header']['clinic']['logo'] ?? null)) {
            unset($document['header']['clinic']['logo']['url']); // a signed link of the moment, not part of the document
        }
        $clinic = Clinic::query()->with('activeLogo.file')->findOrFail($record->clinic_id);
        $doctor = User::query()->with('dentistProfile')->findOrFail($record->doctor_id);
        $people = User::query()->whereIn('id', array_filter([$record->identity_confirmed_by, $record->identity_document_checked_by]))->pluck('name', 'id');
        $person = fn (?string $userId): ?array => $userId === null ? null : ['id' => $userId, 'name' => (string) ($people[$userId] ?? '')];

        $versionIds = [];
        foreach ($document['blocks'] as $block) {
            $versionId = $block['source']['version_id'] ?? null;
            if (is_string($versionId) && ! in_array($versionId, $versionIds, true)) {
                $versionIds[] = $versionId;
            }
        }
        $versions = TemplateVersion::query()->with('template:id,code')->whereIn('id', $versionIds)->get()->keyBy('id');

        return new FinalSnapshot(
            document: $document,
            documentSha256: (string) $party->document_sha256,
            signatory: [
                ...SigningSessionPresenter::signatory($party),
                'review_completed_at' => SigningSessionPresenter::time($party->review_completed_at),
                'signature_captured_at' => SigningSessionPresenter::time($party->signature_captured_at),
                'confirmed_at' => (string) SigningSessionPresenter::time($party->confirmed_at),
                'revision_no' => (int) $party->confirmed_revision_no,
                'signature_sha256' => (string) $party->signature_sha256,
                'signature_file_id' => (string) $party->signature_file_id,
            ],
            doctor: ['id' => $doctor->id, 'name' => $doctor->name, 'licence_no' => $doctor->dentistProfile?->scfhs_license_no],
            clinic: [
                'id' => $clinic->id, 'name_ar' => $clinic->name_ar, 'name_en' => $clinic->name_en, 'timezone' => $clinic->timezone,
                'logo_max_height_mm' => $clinic->logo_max_height_mm, 'logo_id' => $clinic->active_logo_id,
            ],
            identity: [
                'source' => $record->identity_source?->value,
                'confirmed_by' => $person($record->identity_confirmed_by),
                'confirmed_at' => SigningSessionPresenter::time($record->identity_confirmed_at),
                'document_checked_by' => $person($record->identity_document_checked_by),
                'document_checked_at' => SigningSessionPresenter::time($record->identity_document_checked_at),
            ],
            templateVersions: array_values(array_filter(array_map(function (string $vid) use ($versions): ?array {
                $v = $versions->get($vid);

                return $v === null ? null : [
                    'template_id' => $v->template_id, 'code' => $v->template->code, 'version_id' => $v->id,
                    'version_no' => $v->version_no, 'status' => $v->status->value,
                ];
            }, $versionIds))),
            logo: $clinic->activeLogo?->file,
            witnesses: ConsentWitness::ofConsent($record->id)->lockForUpdate()->get()
                ->filter(fn (ConsentWitness $w): bool => $w->signature_file_id !== null)
                ->map(fn (ConsentWitness $w): array => [
                    'full_name' => $w->full_name,
                    'signature_file_id' => (string) $w->signature_file_id,
                    'signature_sha256' => $w->signature_sha256,
                    'signed_at' => (string) SigningSessionPresenter::time($w->signed_at),
                ])->values()->all(),
        );
    }

    /**
     * Render, store and verify. Everything stored here is an orphan until Transaction 2 references it.
     *
     * @return array{0: ConsentFile, 1: ConsentFile, 2: ConsentFile|null} the PDF, the JSON export, the logo snapshot
     */
    private function pipeline(ConsentRecord $record, ConsentScope $scope, FinalSnapshot $snapshot, CarbonImmutable $finalizedAt, string $verificationCode): array
    {
        try {
            $signature = ConsentFile::query()->findOrFail($snapshot->signatory['signature_file_id']);
            $signaturePng = $this->files->read($signature);
            if (! hash_equals($snapshot->signatory['signature_sha256'], hash('sha256', $signaturePng))) {
                throw new \RuntimeException('The stored signature does not match its hash.');
            }
            $witnessPngs = [];
            foreach ($snapshot->witnesses as $witness) {
                $png = $this->files->read(ConsentFile::query()->findOrFail($witness['signature_file_id']));
                if (! hash_equals($witness['signature_sha256'], hash('sha256', $png))) {
                    throw new \RuntimeException('A stored witness signature does not match its hash.');
                }
                $witnessPngs[] = $png;
            }
            $logoPng = $snapshot->logo === null ? null : $this->files->read($snapshot->logo);
            $html = $this->pdf->html($snapshot, $finalizedAt, $verificationCode, $signaturePng, $logoPng, $witnessPngs);

            try {
                $pdf = $this->docgen->renderPdf($html, $this->pdfVariant());
            } catch (DocgenException $e) {
                Log::warning('dc.finalize.pdf_failed', ['consent_id' => $record->id, 'error' => $e->getMessage()]);

                throw new ApiException(502, 'pdf_failed', 'تعذّر إنشاء ملف PDF الآن. لم يتغيّر شيء في الإقرار، ويمكنك المحاولة مرة أخرى.');
            }

            $userId = $scope->user->id;
            $logoFile = $logoPng === null ? null : $this->files->store($record, ConsentFileKind::LogoSnapshot, 'image/png', $logoPng, $userId);
            $pdfFile = $this->files->store($record, ConsentFileKind::FinalPdf, 'application/pdf', $pdf, $userId);
            // Read back what the vault holds: the PDF that was hashed is the PDF that is stored.
            if (! hash_equals(hash('sha256', $pdf), hash('sha256', $this->files->read($pdfFile))) || $pdfFile->sha256 !== hash('sha256', $pdf)) {
                throw new \RuntimeException('The stored PDF does not read back with the same SHA-256.');
            }
            $export = $this->export($record, $snapshot, $finalizedAt, $verificationCode, $pdfFile, $logoFile);
            $jsonFile = $this->files->store($record, ConsentFileKind::JsonExport, 'application/json', $export, $userId);

            return [$pdfFile, $jsonFile, $logoFile];
        } catch (ApiException $e) {
            throw $e;
        } catch (Throwable $e) {
            report($e);

            throw new ApiException(500, 'finalize_failed', 'تعذّر حفظ الإقرار النهائي. لم يتغيّر شيء في الإقرار، ويمكنك المحاولة مرة أخرى.');
        }
    }

    /** The structured export stored beside the PDF (plan §8.5): the snapshot in plain JSON, encrypted by the vault. */
    private function export(ConsentRecord $record, FinalSnapshot $snapshot, CarbonImmutable $finalizedAt, string $verificationCode, ConsentFile $pdf, ?ConsentFile $logo): string
    {
        $signatory = $snapshot->signatory;
        unset($signatory['signature_file_id']);
        $events = ConsentEvent::query()->where('consent_id', $record->id)->orderBy('id')->get()->map(fn (ConsentEvent $e): array => [
            'id' => $e->id, 'event' => $e->event, 'occurred_at' => $e->occurred_at->toIso8601ZuluString(), 'actor_id' => $e->actor_id,
            'actor_role' => $e->actor_role, 'metadata' => (object) $e->metadata, 'prev_hash' => $e->prev_hash, 'hash' => $e->hash,
        ])->all();

        return json_encode([
            'format' => 'dentlegal.consent.export',
            'format_version' => 1,
            'consent' => [
                'id' => $record->id, 'number' => $record->number, 'kind' => $record->kind->value, 'parent_id' => $record->parent_id,
                'supersedes_id' => $record->supersedes_id, 'episode_id' => $record->episode_id, 'patient_id' => $record->patient_id,
                'signed_at' => $finalizedAt->toIso8601ZuluString(), 'verification_code' => $verificationCode,
            ],
            'document' => $snapshot->document,
            'document_sha256' => $snapshot->documentSha256,
            'signatory' => $signatory,
            'witnesses' => array_map(function (array $w): array {
                unset($w['signature_file_id']);

                return $w;
            }, $snapshot->witnesses),
            'doctor' => $snapshot->doctor,
            'clinic' => $snapshot->clinic,
            'identity' => $snapshot->identity,
            'template_versions' => $snapshot->templateVersions,
            'files' => [
                'final_pdf' => ['id' => $pdf->id, 'sha256' => $pdf->sha256, 'size' => $pdf->size_bytes],
                'logo_snapshot' => $logo === null ? null : ['id' => $logo->id, 'sha256' => $logo->sha256, 'size' => $logo->size_bytes],
            ],
            'events_before_finalisation' => $events,
        ], JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_PRETTY_PRINT | JSON_THROW_ON_ERROR);
    }

    /**
     * Finalising a withdrawal withdraws its parent; finalising a correction supersedes the record it corrects (§12.1).
     * An addendum or a GA record changes nothing on its parent.
     */
    private function parentEffects(ConsentRecord $record, ConsentScope $scope, CarbonImmutable $at): void
    {
        $effects = [];
        if ($record->kind === ConsentKind::Withdrawal && $record->parent_id !== null) {
            $effects[] = [$record->parent_id, ConsentStatus::Withdrawn, 'withdrawn_at', ConsentEventType::Withdrawn];
        }
        if ($record->supersedes_id !== null) {
            $effects[] = [$record->supersedes_id, ConsentStatus::Superseded, 'superseded_at', ConsentEventType::Superseded];
        }
        foreach ($effects as [$targetId, $status, $column, $event]) {
            $target = ConsentRecord::query()->whereKey($targetId)->lockForUpdate()->firstOrFail();
            $target->status->assertCanBecome($status);
            $target->forceFill(['status' => $status, $column => $at])->save();
            $this->events->record($target, $event, $scope->user, $scope->role->value, ['by_consent_id' => $record->id, 'by_number' => $record->number]);
        }
    }

    /** PDF/A-3b when configured (DC-D3); null renders a plain PDF. */
    private function pdfVariant(): ?string
    {
        $variant = config('dentlegal.docgen.pdf_variant');

        return is_string($variant) && $variant !== '' ? $variant : null;
    }
}
