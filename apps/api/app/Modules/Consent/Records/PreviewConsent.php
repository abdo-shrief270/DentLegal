<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

use App\Modules\Consent\Composition\Composition;
use App\Modules\Consent\Composition\PatientPlaceholders;
use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Enums\ConsentKind;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\IdentifierType;
use App\Modules\Consent\Http\Resources\LogoResource;
use App\Modules\Consent\Library\TemplateFields;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentProcedure;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\PatientIdentifier;
use App\Modules\Consent\Models\TemplateVersion;
use App\Modules\Consent\Patients\PatientInput;
use App\Modules\Consent\Patients\PatientMasks;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use Illuminate\Database\Eloquent\ModelNotFoundException;
use Illuminate\Support\Facades\DB;

/**
 * `POST /dc/consents/{consent}/preview` (docs/dental-consent-api.md §8, plan story C5.3): the current revision with
 * its header, and a `preview_opened` event for that revision, which finalisation will require (plan §6.3 rule 6).
 * Only while the record is a draft.
 */
final class PreviewConsent
{
    public const TITLE_AR = 'إقرار موافقة مستنيرة';

    public const TITLE_EN = 'Informed consent';

    public function __construct(private readonly ConsentEvents $events) {}

    /** @return array<string, mixed> ConsentDocument */
    public function __invoke(ConsentDirectory $consents, string $id): array
    {
        $scope = $consents->scope;
        [$record, $revision] = DB::transaction(function () use ($consents, $id, $scope): array {
            // Locked, so the status checked here is the status the event is recorded against.
            $record = $consents->query()->whereKey($id)->lockForUpdate()->first() ?? throw new ModelNotFoundException;
            if ($record->status !== ConsentStatus::Draft) {
                throw new ApiException(409, 'consent_not_draft', 'لا يمكن معاينة الإقرار بعد خروجه من حالة المسودة.', ['status' => $record->status->value]);
            }
            $revision = ConsentCustomization::query()->where('consent_id', $record->id)->where('is_current', true)->firstOrFail();
            $this->events->record($record, ConsentEventType::PreviewOpened, $scope->user, $scope->role->value, ['revision_no' => $revision->revision_no]);

            return [$record, $revision];
        });

        return $this->document($record, $revision);
    }

    /**
     * The ConsentDocument of one revision, without recording anything: the customisation routes answer with it, and
     * the signing session shows it. Its canonical form is what the patient's confirmation is bound to (DocumentHash);
     * only this class's invocation counts as the preview a later present needs.
     *
     * @return array<string, mixed>
     */
    public function document(ConsentRecord $record, ConsentCustomization $revision): array
    {
        return [
            'consent_id' => $record->id,
            'number' => $record->number,
            'revision_no' => $revision->revision_no,
            'layout' => $record->language_layout->value,
            'watermark' => $record->uses_draft_content ? Composition::WATERMARK_DRAFT : null,
            'header' => $this->header($record, $revision),
            // §9.5: patient placeholders are filled (masked) only here; a line with a missing optional one is removed.
            'blocks' => PatientPlaceholders::apply(array_map(self::block(...), $revision->content), $this->patientValues($record)),
        ];
    }

    /**
     * A stored block in the contract's key order (jsonb keeps its own order).
     *
     * @param  array<string, mixed>  $b
     * @return array<string, mixed>
     */
    private static function block(array $b): array
    {
        $source = (array) ($b['source'] ?? []);

        return [
            'key' => $b['key'] ?? null, 'group' => $b['group'] ?? null, 'procedure_index' => $b['procedure_index'] ?? null,
            'section_type' => $b['section_type'] ?? null, 'condition' => $b['condition'] ?? null, 'dedupe_key' => $b['dedupe_key'] ?? null,
            'edit_policy' => $b['edit_policy'] ?? null, 'mandatory' => $b['mandatory'] ?? null, 'review_on_change' => $b['review_on_change'] ?? null,
            'body_ar' => $b['body_ar'] ?? null, 'body_en' => $b['body_en'] ?? null,
            'source' => ['template_id' => $source['template_id'] ?? null, 'version_id' => $source['version_id'] ?? null, 'section_id' => $source['section_id'] ?? null],
        ];
    }

    /** @return array<string, mixed> */
    private function header(ConsentRecord $record, ConsentCustomization $revision): array
    {
        $clinic = Clinic::query()->with('activeLogo')->findOrFail($record->clinic_id);
        $doctor = User::query()->with('dentistProfile')->findOrFail($record->doctor_id);
        $patient = $record->patient()->with('identifiers')->firstOrFail();
        $nationalId = $patient->identifiers->first(fn (PatientIdentifier $i): bool => $i->type === IdentifierType::NationalId);
        $mobile = $patient->identifiers->first(fn (PatientIdentifier $i): bool => $i->type === IdentifierType::Mobile);
        $fileNo = $patient->identifiers->filter(fn (PatientIdentifier $i): bool => $i->type === IdentifierType::MedicalFileNo)
            ->sortByDesc('created_at')->first();
        [$titleAr, $titleEn] = $this->title($record, $revision);
        // A GA record lists the treatment it is for.
        $proceduresOf = $record->kind === ConsentKind::Ga && $record->parent_id !== null ? $record->parent_id : $record->id;
        $procedures = ConsentProcedure::query()->where('consent_id', $proceduresOf)->with(['procedure', 'templateVersion'])->orderBy('ordinal')->get();

        return [
            'clinic' => [
                'name_ar' => $clinic->name_ar,
                'name_en' => $clinic->name_en,
                // The form's header line: «المدينة / الفرع» and «الترخيص» (older documents have neither key).
                'city' => $clinic->city,
                'licence_no' => $clinic->licence_no,
                'logo' => $clinic->activeLogo === null ? null : ['url' => LogoResource::url($clinic->activeLogo), 'height_mm' => $clinic->logo_max_height_mm],
            ],
            'doctor' => ['name' => $doctor->name, 'licence_no' => $doctor->dentistProfile?->scfhs_license_no],
            'patient' => [
                'full_name' => $patient->full_name,
                // §9.5: the document shows the national ID in full and the mobile always masked.
                'national_id' => $nationalId?->value,
                'medical_file_no' => $fileNo?->value,
                'mobile_masked' => PatientMasks::mobile($mobile?->value),
                'mobile_owner' => $patient->mobile_owner,
                'age' => $patient->age === null ? null : (int) $patient->age,
                // «الجنس / Sex» of the form; null when not recorded (older documents have no key).
                'sex' => in_array($patient->sex, PatientInput::SEXES, true) ? $patient->sex : null,
            ],
            // «القسم / الوحدة / Dept.» of the form; null when not given (older documents have no key).
            'department' => $record->department,
            'date' => $record->created_at->toDateString(),
            'title_ar' => $titleAr,
            'title_en' => $titleEn,
            'procedures' => $procedures->map(fn (ConsentProcedure $p): array => [
                'name_ar' => $p->procedure->name_ar,
                'name_en' => $p->procedure->name_en,
                'placeholders' => (object) array_filter($p->placeholders, fn (?string $v): bool => $v !== null),
                // Self-contained, like the paper form: every field and option of the version, the chosen ones checked.
                'fields' => TemplateFields::resolve($p->templateVersion->fields, $p->fields),
            ])->values()->all(),
            // A general consent's own template fields, self-contained like a procedure's; [] on other records.
            'fields' => $this->generalFields($record),
            'parent' => $this->parent($record),
        ];
    }

    /**
     * The fields of the general template version the record was composed from, resolved with the doctor's answers.
     *
     * @return list<array<string, mixed>>
     */
    private function generalFields(ConsentRecord $record): array
    {
        if ($record->kind !== ConsentKind::General || $record->general_template_version_id === null) {
            return [];
        }
        $version = TemplateVersion::query()->find($record->general_template_version_id, ['id', 'fields']);

        return TemplateFields::resolve($version?->fields, $record->fields);
    }

    /**
     * §12.3: a withdrawal or an addendum names the signed consent it follows, by number and signing time; null on
     * every other record.
     *
     * @return array{number: string, signed_at: ?string}|null
     */
    private function parent(ConsentRecord $record): ?array
    {
        if (! in_array($record->kind, [ConsentKind::Withdrawal, ConsentKind::Addendum], true) || $record->parent_id === null) {
            return null;
        }
        $parent = ConsentRecord::query()->whereKey($record->parent_id)->first(['id', 'number', 'signed_at']);

        return $parent === null ? null : ['number' => $parent->number, 'signed_at' => $parent->signed_at?->toIso8601ZuluString()];
    }

    /** @return array<string, string|null> */
    private function patientValues(ConsentRecord $record): array
    {
        return PatientPlaceholders::values($record->patient()->with('identifiers')->firstOrFail());
    }

    /**
     * A treatment record has the generic title; a general or GA record has its template's.
     *
     * @return array{0: string, 1: string}
     */
    private function title(ConsentRecord $record, ConsentCustomization $revision): array
    {
        if ($record->kind !== ConsentKind::Treatment) {
            // The first block from a template: a withdrawal or addendum may open with the doctor's own `x1`.
            $templateId = collect($revision->content)->map(fn (array $b): mixed => $b['source']['template_id'] ?? null)->first(fn (mixed $id): bool => is_string($id));
            $template = is_string($templateId) ? ConsentTemplate::query()->find($templateId) : null;
            if ($template !== null) {
                return [$template->title_ar, $template->title_en];
            }
        }

        return [self::TITLE_AR, self::TITLE_EN];
    }
}
