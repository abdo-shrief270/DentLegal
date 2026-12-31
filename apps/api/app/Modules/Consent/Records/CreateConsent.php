<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

use App\Modules\Consent\Composition\Composer;
use App\Modules\Consent\Composition\Composition;
use App\Modules\Consent\Composition\CompositionInput;
use App\Modules\Consent\Composition\PatientPlaceholders;
use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Enums\ConsentKind;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\CustomizationMode;
use App\Modules\Consent\Enums\OcrJobStatus;
use App\Modules\Consent\Library\TemplateFields;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\ConsentProcedure;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\OcrJob;
use App\Modules\Consent\Models\TreatmentEpisode;
use App\Modules\Consent\Patients\PatientDirectory;
use App\Modules\Consent\Support\ConsentScope;
use App\Support\Api\ApiException;
use App\Support\Api\FieldErrors;
use Carbon\CarbonImmutable;
use DateTimeInterface;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;

/**
 * `POST /dc/consents` (docs/dental-consent-api.md §8, plan story C5.1).
 *
 * Checks and composition happen first and only read. Then one transaction writes the treatment episode, the record
 * (status `draft`) with its number, its procedures with the template version each came from, revision 1 of the
 * composed content (`is_current`), and the `created` event; with `ga_planned`, the linked GA record the same way.
 * Then the identity steps of §9 in the record's chain: the staff document check, and for a sheet read by OCR its
 * capture, the confirmation of the patient data and the link to the kept sheet (`exam_sheet_file_id`).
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
        $patient = PatientDirectory::for($scope)->query()->with('identifiers')->whereKey($new->patientId)->first();
        if ($patient === null) {
            FieldErrors::fail('patient_id', 'not_found', 'المريض غير موجود.');
        }
        $ocrJob = $new->ocrJobId === null ? null : $this->confirmedOcrJob($consents, $new->ocrJobId, $new->patientId);

        $demo = Clinic::query()->whereKey($consents->clinicId())->where('is_demo', true)->exists();
        $main = $this->composer->compose(new CompositionInput(
            $new->kind, $new->procedures, $new->localAnaesthesia, $new->radiography, $new->isMinor, $demo, $new->generalTemplateId,
        ));
        // The GA record has only its GA template: no LA or radiography content, so both answers are false there.
        $ga = $new->gaPlanned ? $this->composer->compose(new CompositionInput(
            ConsentKind::Ga, $new->procedures, false, false, $new->isMinor, $demo,
        )) : null;
        $answers = self::fieldAnswers($new, $main);
        $generalAnswers = self::generalAnswers($new, $main);
        // §9.5: the name, national ID and mobile the content uses must exist; they are filled when the document is shown.
        $values = PatientPlaceholders::values($patient);
        PatientPlaceholders::assertRequiredPresent([...$main->blocks, ...($ga === null ? [] : $ga->blocks)], $values);

        try {
            $record = DB::transaction(fn (): ConsentRecord => $this->write($consents, $new, $main, $ga, $idempotencyKey, $ocrJob, $answers, $generalAnswers));
        } catch (QueryException $e) {
            // A concurrent double tap lost the race on the idempotency unique index: return the winner's record.
            if ($idempotencyKey !== null && ($existing = $this->replay($consents, $idempotencyKey)) !== null) {
                return $existing;
            }
            throw $e;
        }

        return $consents->findOrFail($record->id);
    }

    /**
     * @param  array<int, array<string, mixed>>  $answers  1-based procedure index => its normalised field answers
     * @param  array<string, mixed>  $generalAnswers  a general consent's normalised field answers
     */
    private function write(ConsentDirectory $consents, NewConsent $new, Composition $main, ?Composition $ga, ?string $idempotencyKey, ?OcrJob $ocrJob, array $answers, array $generalAnswers): ConsentRecord
    {
        $scope = $consents->scope;
        $sheetId = $ocrJob === null ? null : $this->examSheetOf($ocrJob, $new->patientId);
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
            'exam_sheet_file_id' => $sheetId, 'department' => $new->department,
            ...$new->idDocumentChecked ? ['identity_document_checked_by' => $scope->user->id, 'identity_document_checked_at' => now()] : [],
        ];

        $record = ConsentRecord::query()->create([
            ...$common, 'number' => $number, 'kind' => $new->kind, 'specialty_id' => $main->specialtyId,
            'local_anaesthesia' => $new->localAnaesthesia, 'radiography' => $new->radiography,
            'uses_draft_content' => $main->usesDraftContent(), 'supersedes_id' => $new->supersedesId,
            // A general record keeps the version its fields are defined by; an object even when empty, so it reads `{}`.
            'general_template_version_id' => $new->kind === ConsentKind::General ? $main->main?->version->id : null,
            'fields' => (object) $generalAnswers,
        ]);
        foreach ($main->procedureVersions as $n => $resolved) {
            ConsentProcedure::query()->create([
                'consent_id' => $record->id, 'procedure_id' => $new->procedures[$n - 1]->procedureId,
                'template_version_id' => $resolved->version->id, 'ordinal' => $n,
                'placeholders' => self::placeholders($new->procedures[$n - 1]->placeholders),
                // An object even when empty, so the column reads `{}`.
                'fields' => (object) ($answers[$n] ?? []),
            ]);
        }
        $this->firstRevision($record, $main, $scope->user->id);
        $this->events->record($record, ConsentEventType::Created, $scope->user, $scope->role->value, [
            'kind' => $record->kind->value, 'revision_no' => 1, 'procedures_count' => count($main->procedureVersions),
            'uses_draft_content' => $main->usesDraftContent(), 'identity_source' => $new->identitySource->value,
            'ocr_job_id' => $new->ocrJobId, 'idempotent' => $idempotencyKey !== null,
            ...$new->supersedesId === null ? [] : ['supersedes_id' => $new->supersedesId],
        ]);
        $this->identityEvents($scope, $record, $new, $ocrJob, $sheetId, withReading: true);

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
            $this->identityEvents($scope, $gaRecord, $new, $ocrJob, $sheetId, withReading: false);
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

    /**
     * The doctor's answers to each procedure's template fields, checked against the version that procedure resolved to
     * (unknown fields or options, missing required ones: 422 on `procedures.{i}.fields.{key}`), normalised.
     *
     * @return array<int, array<string, mixed>> 1-based procedure index => answers
     */
    private static function fieldAnswers(NewConsent $new, Composition $main): array
    {
        $errors = FieldErrors::make();
        $answers = [];
        foreach ($main->procedureVersions as $n => $resolved) {
            $answers[$n] = TemplateFields::answers($resolved->version->fields, $new->procedures[$n - 1]->fields, 'procedures.'.($n - 1).'.fields', $errors);
        }
        $errors->throwIfAny();

        return $answers;
    }

    /**
     * A general consent's answers to its template's fields, checked against the version the template resolved to
     * (unknown fields or options, missing required ones: 422 on `fields.{key}`), normalised. Empty for other kinds.
     *
     * @return array<string, mixed>
     */
    private static function generalAnswers(NewConsent $new, Composition $main): array
    {
        if ($new->kind !== ConsentKind::General || $main->main === null) {
            return [];
        }
        $errors = FieldErrors::make();
        $answers = TemplateFields::answers($main->main->version->fields, $new->fields, 'fields', $errors);
        $errors->throwIfAny();

        return $answers;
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
    private function confirmedOcrJob(ConsentDirectory $consents, string $jobId, string $patientId): OcrJob
    {
        $job = OcrJob::query()->whereKey($jobId)
            ->where('doctor_id', $consents->doctorId())->where('clinic_id', $consents->clinicId())
            ->where('status', OcrJobStatus::Confirmed->value)->where('patient_id', $patientId)->first();

        return $job ?? throw new ApiException(422, 'ocr_job_invalid', 'قراءة ورقة الفحص غير مؤكدة أو تخص مريضًا آخر.');
    }

    /** The job's sheet, when it is still stored and was confirmed for this patient (§9.4). */
    private function examSheetOf(OcrJob $job, string $patientId): ?string
    {
        if ($job->image_file_id === null) {
            return null;
        }
        $id = ConsentFile::query()->whereKey($job->image_file_id)->where('kind', ConsentFileKind::ExamSheet->value)
            ->where('patient_id', $patientId)->value('id');

        return is_string($id) ? $id : null;
    }

    /**
     * The identity steps that happened before the record existed, in its own chain (§9.2, §9.4, §9.6): ids, times
     * and field names only, never a value. The GA record carries the document check and the sheet link; the reading
     * itself is recorded once, on the treatment or general record.
     */
    private function identityEvents(ConsentScope $scope, ConsentRecord $record, NewConsent $new, ?OcrJob $job, ?string $sheetId, bool $withReading): void
    {
        $role = $scope->role->value;
        if ($new->idDocumentChecked) {
            $this->events->record($record, ConsentEventType::IdentityDocumentChecked, $scope->user, $role);
        }
        if ($job !== null && $withReading) {
            $this->events->record($record, ConsentEventType::ExamSheetCaptured, $scope->user, $role, [
                'ocr_job_id' => $job->id, 'file_id' => $sheetId, 'captured_at' => self::at($job->created_at),
            ]);
            $this->events->record($record, ConsentEventType::PatientDataConfirmed, $scope->user, $role, [
                'ocr_job_id' => $job->id, 'corrected_fields' => $job->corrected_fields,
                'confirmed_at' => $job->completed_at === null ? null : self::at($job->completed_at),
            ]);
        }
        if ($sheetId !== null) {
            $this->events->record($record, ConsentEventType::ExamSheetLinked, $scope->user, $role, [
                'file_id' => $sheetId, 'ocr_job_id' => $job?->id,
            ]);
        }
    }

    /** A time in event metadata: UTC, whole seconds. */
    private static function at(DateTimeInterface $at): string
    {
        return CarbonImmutable::instance($at)->utc()->format('Y-m-d\TH:i:s\Z');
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
