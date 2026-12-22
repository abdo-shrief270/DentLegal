<?php

declare(strict_types=1);

namespace App\Modules\Consent\Signing;

use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\SignatoryRole;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentSignatory;
use App\Modules\Consent\Models\ConsentWitness;
use App\Modules\Consent\Records\ConsentDirectory;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Consent\Records\DocumentHash;
use App\Modules\Consent\Records\PreviewConsent;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Documents\DocumentVault;
use App\Support\Api\ApiException;
use App\Support\Api\FieldErrors;
use Closure;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use LogicException;

/**
 * The patient signing session (docs/dental-consent-api.md §11; statuses §9.1). Every step locks the consent row
 * (`FOR UPDATE`) in one transaction, checks the status through ConsentStatus::assertCanBecome, writes, and appends its
 * event to the hash chain, so two taps (or two devices) can't both move one record: the second sees the new status.
 *
 * The signing party is the record's one non-doctor `consent_signatories` row. The signature is temporary: one
 * encrypted `consent_files` row of kind `signature`, replaced by a new drawing, deleted on decline and send-back, and
 * (phase 5) after the final PDF holds it. Its SHA-256 goes into `consent_signature_hashes` for good, so the same image
 * can never be accepted again.
 *
 * Optional witnesses (§11.1, at most two) are added and removed while the record awaits the doctor: each a name and a
 * drawing stored exactly like the signatory's. They are outside the document, so they never change its hash. Leaving
 * the session (send-back, cancel, a new present) deletes them with their drawings.
 */
final class SigningSessions
{
    public function __construct(
        private readonly ConsentEvents $events,
        private readonly PreviewConsent $preview,
        private readonly DocumentVault $vault,
    ) {}

    /**
     * draft → awaiting_patient_review, with a fresh signatory.
     *
     * @param  array{role: string, full_name?: string|null, relation?: string|null, id_number?: string|null}  $signatory
     * @return array{session: array<string, mixed>, document: array<string, mixed>}
     */
    public function present(ConsentDirectory $consents, string $id, array $signatory): array
    {
        $role = SignatoryRole::from($signatory['role']);
        [$record, $revision, $party] = $this->step($consents, $id, function (ConsentRecord $record, ConsentCustomization $revision, ConsentScope $scope) use ($role, $signatory): ConsentSignatory {
            $record->status->assertCanBecome(ConsentStatus::AwaitingPatientReview);
            $previewed = ConsentEvent::query()->where('consent_id', $record->id)->where('event', ConsentEventType::PreviewOpened->value)
                ->whereRaw("(metadata->>'revision_no')::int = ?", [$revision->revision_no])->exists();
            if (! $previewed) {
                throw new ApiException(409, 'preview_required', 'افتح معاينة الإقرار بنصه الحالي قبل عرضه على المريض.', ['revision_no' => $revision->revision_no]);
            }
            // A minor's record is signed by the guardian only, never the patient or a representative (DC-D14).
            if ($record->is_minor && $role !== SignatoryRole::Guardian) {
                FieldErrors::fail('signatory.role', 'guardian_required', 'الإقرار لقاصر: يوقّعه وليّ الأمر.');
            }
            // An earlier session of this record (sent back to draft) leaves no signing party behind.
            foreach ($this->parties($record) as $old) {
                $this->discard($old);
            }
            $this->discardWitnesses($record);
            $party = new ConsentSignatory;
            $party->forceFill([
                'consent_id' => $record->id,
                'role' => $role,
                'full_name' => $role === SignatoryRole::Patient ? $record->patient()->firstOrFail()->full_name : (string) $signatory['full_name'],
                'relation' => $role === SignatoryRole::Patient ? null : ($signatory['relation'] ?? null),
                'id_number' => $role === SignatoryRole::Patient ? null : ($signatory['id_number'] ?? null),
            ])->save();
            $this->move($record, ConsentStatus::AwaitingPatientReview);
            $this->record($scope, $record, ConsentEventType::Presented, $revision, ['signatory_role' => $role->value]);

            return $party;
        });

        return ['session' => SigningSessionPresenter::session($record, $revision, $party), 'document' => $this->preview->document($record, $revision)];
    }

    /**
     * awaiting_patient_review → awaiting_signature, once the text the patient scrolled through is still the current one.
     *
     * @return array<string, mixed> SigningSession
     */
    public function reviewComplete(ConsentDirectory $consents, string $id, int $revisionNo, string $documentSha256): array
    {
        [$record, $revision, $party] = $this->step($consents, $id, function (ConsentRecord $record, ConsentCustomization $revision, ConsentScope $scope) use ($revisionNo, $documentSha256): ConsentSignatory {
            $record->status->assertCanBecome(ConsentStatus::AwaitingSignature);
            $this->assertSameDocument($record, $revision, $revisionNo, $documentSha256);
            $party = $this->party($record);
            $party->forceFill(['review_completed_at' => now()])->save();
            $this->move($record, ConsentStatus::AwaitingSignature);
            $this->record($scope, $record, ConsentEventType::ReviewCompleted, $revision);

            return $party;
        });

        return SigningSessionPresenter::session($record, $revision, $party);
    }

    /**
     * Stores (or replaces) the temporary signature while the record is awaiting_signature; the status stays.
     *
     * @return array<string, mixed> SigningSession
     */
    public function signature(ConsentDirectory $consents, string $id, int $revisionNo, string $png): array
    {
        SignatureImage::assertAcceptable($png);
        $sha256 = hash('sha256', $png);
        $userId = $consents->scope->user->id;

        [$record, $revision, $party] = $this->step($consents, $id, function (ConsentRecord $record, ConsentCustomization $revision, ConsentScope $scope) use ($revisionNo, $png, $sha256, $userId): ConsentSignatory {
            if ($record->status !== ConsentStatus::AwaitingSignature) {
                throw ApiException::invalidState('لا يمكن حفظ التوقيع في هذه المرحلة من الإقرار.', ['status' => $record->status->value]);
            }
            $this->assertCurrentRevision($revision, $revisionNo);
            $party = $this->party($record);
            // The same upload sent again (the answer was lost on the way): nothing new happens.
            if ($party->signature_file_id !== null && $party->signature_sha256 === $sha256) {
                return $party;
            }
            $fresh = DB::table('consent_signature_hashes')->insertOrIgnore(['sha256' => $sha256, 'created_at' => now()]);
            if ($fresh !== 1) {
                throw SignatureImage::invalid('reused');
            }
            $replaced = $this->dropSignature($party);
            $file = $this->storeSignature($record, $userId, $png, $sha256);
            $party->forceFill(['signature_file_id' => $file->id, 'signature_sha256' => $sha256, 'signature_captured_at' => now()])->save();
            $this->record($scope, $record, ConsentEventType::SignatureCaptured, $revision, ['file_id' => $file->id, 'replaced' => $replaced]);

            return $party;
        });

        return SigningSessionPresenter::session($record, $revision, $party);
    }

    /**
     * awaiting_signature → awaiting_doctor_finalization: the explicit "I agree" with the exact revision and document.
     *
     * @return array<string, mixed> SigningSession
     */
    public function confirm(ConsentDirectory $consents, string $id, int $revisionNo, string $documentSha256): array
    {
        [$record, $revision, $party] = $this->step($consents, $id, function (ConsentRecord $record, ConsentCustomization $revision, ConsentScope $scope) use ($revisionNo, $documentSha256): ConsentSignatory {
            $record->status->assertCanBecome(ConsentStatus::AwaitingDoctorFinalization);
            $this->assertSameDocument($record, $revision, $revisionNo, $documentSha256);
            $party = $this->party($record);
            if ($party->signature_file_id === null) {
                throw new ApiException(409, 'signature_required', 'لم يُحفظ توقيع بعد. اطلب من الموقّع التوقيع أولًا.');
            }
            $now = now();
            $party->forceFill([
                'confirmed_at' => $now, 'confirmed_revision_no' => $revision->revision_no, 'document_sha256' => strtolower($documentSha256),
            ])->save();
            $record->forceFill(['patient_ack_at' => $now]);
            $this->move($record, ConsentStatus::AwaitingDoctorFinalization);
            $this->record($scope, $record, ConsentEventType::ConsentConfirmed, $revision);

            return $party;
        });

        return SigningSessionPresenter::session($record, $revision, $party);
    }

    /**
     * awaiting_patient_review | awaiting_signature → declined. The temporary signature goes.
     *
     * @return array<string, mixed> SigningSession
     */
    public function decline(ConsentDirectory $consents, string $id, ?string $reasonCode): array
    {
        [$record, $revision, $party] = $this->step($consents, $id, function (ConsentRecord $record, ConsentCustomization $revision, ConsentScope $scope) use ($reasonCode): ConsentSignatory {
            $record->status->assertCanBecome(ConsentStatus::Declined);
            $party = $this->party($record);
            $this->dropSignature($party);
            $party->forceFill(['decline_reason' => $reasonCode])->save();
            $record->forceFill(['declined_at' => now()]);
            $this->move($record, ConsentStatus::Declined);
            $this->record($scope, $record, ConsentEventType::Declined, $revision, ['reason_code' => $reasonCode]);

            return $party;
        });

        return SigningSessionPresenter::session($record, $revision, $party);
    }

    /**
     * awaiting_doctor_finalization → draft, by the doctor only. The signature and the confirmation are discarded.
     *
     * @return array<string, mixed> SigningSession
     */
    public function sendBack(ConsentDirectory $consents, string $id): array
    {
        if (! $consents->scope->isDoctor()) {
            throw ApiException::forbidden('doctor_required', 'إعادة الإقرار إلى المسودة من صلاحية الطبيب فقط.');
        }
        [$record, $revision] = $this->step($consents, $id, function (ConsentRecord $record, ConsentCustomization $revision, ConsentScope $scope): null {
            self::assertFrom($record, [ConsentStatus::AwaitingDoctorFinalization], ConsentStatus::Draft);
            foreach ($this->parties($record) as $party) {
                $this->discard($party);
            }
            $this->discardWitnesses($record);
            $record->forceFill(['patient_ack_at' => null]);
            $this->move($record, ConsentStatus::Draft);
            $this->record($scope, $record, ConsentEventType::SentBack, $revision);

            return null;
        });

        return SigningSessionPresenter::session($record, $revision, null);
    }

    /**
     * awaiting_patient_review | awaiting_signature → draft (§12.1): the staff left patient mode before the patient
     * confirmed. Like send-back, the signing party goes with any temporary signature.
     *
     * @return array<string, mixed> SigningSession
     */
    public function cancel(ConsentDirectory $consents, string $id): array
    {
        [$record, $revision] = $this->step($consents, $id, function (ConsentRecord $record, ConsentCustomization $revision, ConsentScope $scope): null {
            $from = $record->status;
            self::assertFrom($record, [ConsentStatus::AwaitingPatientReview, ConsentStatus::AwaitingSignature], ConsentStatus::Draft);
            $hadSignature = false;
            foreach ($this->parties($record) as $party) {
                $hadSignature = $hadSignature || $party->signature_file_id !== null;
                $this->discard($party);
            }
            $this->discardWitnesses($record);
            $this->move($record, ConsentStatus::Draft);
            $this->record($scope, $record, ConsentEventType::SessionCancelled, $revision, ['from_status' => $from->value, 'signature_deleted' => $hadSignature]);

            return null;
        });

        return SigningSessionPresenter::session($record, $revision, null);
    }

    /**
     * Adds a witness (§11.1) while the record is awaiting_doctor_finalization: the full name and a fresh drawing, checked
     * and stored like the signatory's signature. The same drawing sent again for a witness this record already holds (a
     * retry after a lost answer) returns that witness and changes nothing.
     *
     * @return array{0: array{id: string, full_name: string, signed_at: string|null}, 1: bool} the witness, and whether it is new
     */
    public function addWitness(ConsentDirectory $consents, string $id, string $fullName, string $png): array
    {
        SignatureImage::assertAcceptable($png);
        $sha256 = hash('sha256', $png);
        $userId = $consents->scope->user->id;

        [, , [$witness, $created]] = $this->step($consents, $id, function (ConsentRecord $record, ConsentCustomization $revision, ConsentScope $scope) use ($fullName, $png, $sha256, $userId): array {
            self::assertCollectingWitnesses($record);
            $witnesses = ConsentWitness::ofConsent($record->id)->lockForUpdate()->get();
            $same = $witnesses->first(fn (ConsentWitness $w): bool => $w->signature_file_id !== null && $w->signature_sha256 === $sha256);
            if ($same !== null) {
                return [$same, false];
            }
            if ($witnesses->count() >= ConsentWitness::MAX) {
                throw new ApiException(409, 'witness_limit', 'يمكن إضافة شاهدَين على الأكثر. احذف أحدهما لإضافة غيره.', ['max' => ConsentWitness::MAX]);
            }
            $fresh = DB::table('consent_signature_hashes')->insertOrIgnore(['sha256' => $sha256, 'created_at' => now()]);
            if ($fresh !== 1) {
                throw SignatureImage::invalid('reused');
            }
            $file = $this->storeSignature($record, $userId, $png, $sha256);
            $witness = new ConsentWitness;
            $witness->forceFill([
                'consent_id' => $record->id, 'full_name' => $fullName, 'signature_file_id' => $file->id,
                'signature_sha256' => $sha256, 'signed_at' => now(), 'created_by' => $userId,
            ])->save();
            $this->record($scope, $record, ConsentEventType::WitnessAdded, $revision, [
                'witness_id' => $witness->id, 'file_id' => $file->id, 'witnesses' => $witnesses->count() + 1,
            ]);

            return [$witness, true];
        });

        return [SigningSessionPresenter::witness($witness), $created];
    }

    /** Removes a witness with its drawing while the record is awaiting_doctor_finalization (§11.1). */
    public function removeWitness(ConsentDirectory $consents, string $id, string $witnessId): void
    {
        $this->step($consents, $id, function (ConsentRecord $record, ConsentCustomization $revision, ConsentScope $scope) use ($witnessId): null {
            $witness = ConsentWitness::query()->where('consent_id', $record->id)->whereKey(strtolower($witnessId))->lockForUpdate()->first()
                ?? throw new ModelNotFoundException;
            self::assertCollectingWitnesses($record);
            $fileId = $witness->signature_file_id;
            $witness->delete();
            if ($fileId !== null) {
                $this->deleteFile($fileId);
            }
            $this->record($scope, $record, ConsentEventType::WitnessRemoved, $revision, ['witness_id' => $witness->id, 'file_id' => $fileId]);

            return null;
        });
    }

    /** Witnesses are added and removed only between the confirmation and the finalisation: 409 `invalid_state` otherwise. */
    private static function assertCollectingWitnesses(ConsentRecord $record): void
    {
        if ($record->status !== ConsentStatus::AwaitingDoctorFinalization) {
            throw ApiException::invalidState('لا يمكن تعديل الشهود في هذه المرحلة من الإقرار.', ['status' => $record->status->value]);
        }
    }

    /**
     * A step to `$to` that only some of the statuses allowed to reach it may take: 409 `invalid_transition` otherwise.
     *
     * @param  list<ConsentStatus>  $from
     */
    private static function assertFrom(ConsentRecord $record, array $from, ConsentStatus $to): void
    {
        if (! in_array($record->status, $from, true)) {
            throw new ApiException(409, 'invalid_transition', 'لا يمكن نقل الإقرار إلى هذه الحالة من حالته الحالية.', [
                'from' => $record->status->value, 'to' => $to->value,
            ]);
        }
    }

    /**
     * Locks the record in scope and its current revision, runs `$work` in the same transaction.
     *
     * @template T
     *
     * @param  Closure(ConsentRecord, ConsentCustomization, ConsentScope): T  $work
     * @return array{0: ConsentRecord, 1: ConsentCustomization, 2: T}
     */
    private function step(ConsentDirectory $consents, string $id, Closure $work): array
    {
        return DB::transaction(function () use ($consents, $id, $work): array {
            $record = $consents->query()->whereKey(strtolower($id))->lockForUpdate()->first() ?? throw new ModelNotFoundException;
            $revision = ConsentCustomization::query()->where('consent_id', $record->id)->where('is_current', true)->firstOrFail();
            $result = $work($record, $revision, $consents->scope);

            return [$record, $revision, $result];
        });
    }

    private function move(ConsentRecord $record, ConsentStatus $to): void
    {
        $record->status->assertCanBecome($to);
        $record->status = $to;
        $record->save();
    }

    /** @param array<string, mixed> $metadata */
    private function record(ConsentScope $scope, ConsentRecord $record, ConsentEventType $event, ConsentCustomization $revision, array $metadata = []): void
    {
        $this->events->record($record, $event, $scope->user, $scope->role->value, ['revision_no' => $revision->revision_no, ...$metadata]);
    }

    private function assertCurrentRevision(ConsentCustomization $revision, int $revisionNo): void
    {
        if ($revisionNo !== $revision->revision_no) {
            throw new ApiException(409, 'revision_conflict', 'تغيّر نص الإقرار. أعد فتحه لعرض النص الحالي.', ['current_revision_no' => $revision->revision_no]);
        }
    }

    /** The revision is the current one and the document the patient saw hashes like the server's. */
    private function assertSameDocument(ConsentRecord $record, ConsentCustomization $revision, int $revisionNo, string $documentSha256): void
    {
        $this->assertCurrentRevision($revision, $revisionNo);
        if (! hash_equals(DocumentHash::of($this->preview->document($record, $revision)), strtolower($documentSha256))) {
            throw new ApiException(409, 'document_changed', 'تغيّر محتوى الإقرار المعروض. أعد فتحه لعرض النص الحالي.', ['revision_no' => $revision->revision_no]);
        }
    }

    /** @return iterable<ConsentSignatory> */
    private function parties(ConsentRecord $record): iterable
    {
        return ConsentSignatory::query()->where('consent_id', $record->id)->where('role', '!=', SignatoryRole::Doctor->value)->lockForUpdate()->get();
    }

    private function party(ConsentRecord $record): ConsentSignatory
    {
        return ConsentSignatory::query()->where('consent_id', $record->id)->where('role', '!=', SignatoryRole::Doctor->value)
            ->lockForUpdate()->first() ?? throw new LogicException('A presented consent has a signing party.');
    }

    private function storeSignature(ConsentRecord $record, string $userId, string $png, string $sha256): ConsentFile
    {
        $id = (string) Str::uuid7();
        // The file id is bound into the ciphertext, so it is set here, not by HasUuids.
        $stored = $this->vault->store($id, $png, 'consent');
        DB::afterRollBack(fn () => $this->vault->delete($stored['storage_key']));
        $file = (new ConsentFile)->forceFill([
            'id' => $id, 'consent_id' => $record->id, 'clinic_id' => $record->clinic_id, 'kind' => ConsentFileKind::Signature,
            'mime' => 'image/png', 'size_bytes' => strlen($png), 'sha256' => $sha256, 'created_by' => $userId, ...$stored,
        ]);
        $file->save();

        return $file;
    }

    /** Deletes the party's temporary signature and keeps the party. True if there was one. */
    private function dropSignature(ConsentSignatory $party): bool
    {
        $fileId = $party->signature_file_id;
        if ($fileId === null) {
            return false;
        }
        $party->forceFill(['signature_file_id' => null])->save();
        $this->deleteFile($fileId);

        return true;
    }

    /** Deletes the party with its temporary signature. */
    private function discard(ConsentSignatory $party): void
    {
        $fileId = $party->signature_file_id;
        $party->delete();
        if ($fileId !== null) {
            $this->deleteFile($fileId);
        }
    }

    /** Deletes the record's witnesses with their drawings (the session they witnessed is gone). */
    private function discardWitnesses(ConsentRecord $record): void
    {
        foreach (ConsentWitness::query()->where('consent_id', $record->id)->lockForUpdate()->get() as $witness) {
            $fileId = $witness->signature_file_id;
            $witness->delete();
            if ($fileId !== null) {
                $this->deleteFile($fileId);
            }
        }
    }

    /** The row now, the encrypted blob once the transaction commits. The hash stays in `consent_signature_hashes`. */
    private function deleteFile(string $fileId): void
    {
        $file = ConsentFile::query()->whereKey($fileId)->where('kind', ConsentFileKind::Signature->value)->firstOrFail();
        $storageKey = $file->storage_key;
        $file->delete();
        DB::afterCommit(fn () => $this->vault->delete($storageKey));
    }
}
