<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

use App\Modules\Consent\Composition\Composer;
use App\Modules\Consent\Composition\Composition;
use App\Modules\Consent\Composition\CompositionInput;
use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Enums\ConsentKind;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\CustomizationMode;
use App\Modules\Consent\Enums\OcrJobStatus;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentProcedure;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\OcrJob;
use App\Modules\Consent\Models\TreatmentEpisode;
use App\Modules\Consent\Patients\PatientDirectory;
use App\Support\Api\ApiException;
use App\Support\Api\FieldErrors;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;

/**
 * `POST /dc/consents` (docs/dental-consent-api.md §8, plan story C5.1).
 *
 * Checks and composition happen first and only read. Then one transaction writes the treatment episode, the record
 * (status `draft`) with its number, its procedures with the template version each came from, revision 1 of the
 * composed content (`is_current`), and the `created` event; with `ga_planned`, the linked GA record the same way.
 * An `Idempotency-Key` makes a repeated request return the record the first one created.
 */
final class CreateConsent
{
    public function __construct(
        private readonly Composer $composer,
        private readonly ConsentNumbers $numbers,
        private readonly ConsentEvents $events,
    ) {}

    public function __invoke(ConsentDirectory $consents, NewConsent $new, ?string $idempotencyKey): ConsentRecord
    {
        if ($idempotencyKey !== null && ($existing = $this->replay($consents, $idempotencyKey)) !== null) {
            return $existing;
        }

        $scope = $consents->scope;
        if (! PatientDirectory::for($scope)->query()->whereKey($new->patientId)->exists()) {
            FieldErrors::fail('patient_id', 'not_found', 'المريض غير موجود.');
        }
        if ($new->ocrJobId !== null) {
            $this->assertConfirmedOcrJob($consents, $new->ocrJobId, $new->patientId);
        }

        $demo = Clinic::query()->whereKey($consents->clinicId())->where('is_demo', true)->exists();
        $main = $this->composer->compose(new CompositionInput(
            $new->kind, $new->procedures, $new->localAnaesthesia, $new->radiography, $new->isMinor, $demo, $new->generalTemplateId,
        ));
        // The GA record has only its GA template: no LA or radiography content, so both answers are false there.
        $ga = $new->gaPlanned ? $this->composer->compose(new CompositionInput(
            ConsentKind::Ga, $new->procedures, false, false, $new->isMinor, $demo,
        )) : null;

        try {
            $record = DB::transaction(fn (): ConsentRecord => $this->write($consents, $new, $main, $ga, $idempotencyKey));
        } catch (QueryException $e) {
            // A concurrent double tap lost the race on the idempotency unique index: return the winner's record.
            if ($idempotencyKey !== null && ($existing = $this->replay($consents, $idempotencyKey)) !== null) {
                return $existing;
            }
            throw $e;
        }

        return $consents->findOrFail($record->id);
    }

    private function write(ConsentDirectory $consents, NewConsent $new, Composition $main, ?Composition $ga, ?string $idempotencyKey): ConsentRecord
    {
        $scope = $consents->scope;
        $episode = TreatmentEpisode::query()->create([
            'doctor_id' => $consents->doctorId(), 'clinic_id' => $consents->clinicId(), 'patient_id' => $new->patientId,
            'ga_planned' => $ga !== null, 'idempotency_key' => $idempotencyKey,
        ]);
        $number = $this->numbers->next((int) now()->format('Y'));
        $common = [
            'episode_id' => $episode->id, 'doctor_id' => $consents->doctorId(), 'clinic_id' => $consents->clinicId(),
            'patient_id' => $new->patientId, 'status' => ConsentStatus::Draft, 'is_minor' => $new->isMinor,
            'language_layout' => $new->layout, 'identity_source' => $new->identitySource,
            'identity_confirmed_by' => $scope->user->id, 'identity_confirmed_at' => now(), 'created_by' => $scope->user->id,
        ];

        $record = ConsentRecord::query()->create([
            ...$common, 'number' => $number, 'kind' => $new->kind, 'specialty_id' => $main->specialtyId,
            'local_anaesthesia' => $new->localAnaesthesia, 'radiography' => $new->radiography,
            'uses_draft_content' => $main->usesDraftContent(),
        ]);
        foreach ($main->procedureVersions as $n => $resolved) {
            ConsentProcedure::query()->create([
                'consent_id' => $record->id, 'procedure_id' => $new->procedures[$n - 1]->procedureId,
                'template_version_id' => $resolved->version->id, 'ordinal' => $n,
                'placeholders' => self::placeholders($new->procedures[$n - 1]->placeholders),
            ]);
        }
        $this->firstRevision($record, $main, $scope->user->id);
        $this->events->record($record, ConsentEventType::Created, $scope->user, $scope->role->value, [
            'kind' => $record->kind->value, 'revision_no' => 1, 'procedures_count' => count($main->procedureVersions),
            'uses_draft_content' => $main->usesDraftContent(), 'identity_source' => $new->identitySource->value,
            'ocr_job_id' => $new->ocrJobId, 'idempotent' => $idempotencyKey !== null,
        ]);

        if ($ga !== null) {
            $gaRecord = ConsentRecord::query()->create([
                ...$common, 'number' => ConsentNumbers::ga($number), 'kind' => ConsentKind::Ga, 'parent_id' => $record->id,
                'specialty_id' => $ga->specialtyId, 'local_anaesthesia' => false, 'radiography' => false,
                'uses_draft_content' => $ga->usesDraftContent(),
            ]);
            $this->firstRevision($gaRecord, $ga, $scope->user->id);
            $this->events->record($gaRecord, ConsentEventType::Created, $scope->user, $scope->role->value, [
                'kind' => ConsentKind::Ga->value, 'revision_no' => 1, 'parent_id' => $record->id,
                'uses_draft_content' => $ga->usesDraftContent(), 'identity_source' => $new->identitySource->value,
            ]);
        }

        return $record;
    }

    /** Rule 7: the composed blocks, without the header, as revision 1. The template versions are never written to. */
    private function firstRevision(ConsentRecord $record, Composition $composition, string $authorId): void
    {
        ConsentCustomization::query()->create([
            'consent_id' => $record->id, 'revision_no' => 1, 'mode' => CustomizationMode::SavedVersion,
            'author_id' => $authorId, 'content' => $composition->blocks, 'is_current' => true,
        ]);
    }

    /** The record an earlier request with this key created (the treatment or general one, never its GA record). */
    private function replay(ConsentDirectory $consents, string $key): ?ConsentRecord
    {
        $episodeId = TreatmentEpisode::query()->where('doctor_id', $consents->doctorId())->where('clinic_id', $consents->clinicId())
            ->where('idempotency_key', $key)->value('id');
        if ($episodeId === null) {
            return null;
        }
        $id = $consents->query()->where('episode_id', $episodeId)->whereNull('parent_id')->value('id');

        return $id === null ? null : $consents->find((string) $id);
    }

    /**
     * The sheet must have been read for this doctor in this clinic and confirmed for this patient. 422
     * `ocr_job_invalid` otherwise, without saying which.
     */
    private function assertConfirmedOcrJob(ConsentDirectory $consents, string $jobId, string $patientId): void
    {
        $ok = OcrJob::query()->whereKey($jobId)
            ->where('doctor_id', $consents->doctorId())->where('clinic_id', $consents->clinicId())
            ->where('status', OcrJobStatus::Confirmed->value)->where('patient_id', $patientId)->exists();
        if (! $ok) {
            throw new ApiException(422, 'ocr_job_invalid', 'قراءة ورقة الفحص غير مؤكدة أو تخص مريضًا آخر.');
        }
    }

    /**
     * @param  array<string, string|null>  $placeholders
     * @return array<string, string|null>
     */
    private static function placeholders(array $placeholders): array
    {
        return array_map(fn (?string $v): ?string => $v === null || trim($v) === '' ? null : trim($v), $placeholders);
    }
}
