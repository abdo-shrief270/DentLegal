<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

use App\Modules\Consent\Enums\TemplateVersionStatus;
use App\Modules\Consent\Library\TemplateFields;
use App\Modules\Consent\Models\ConsentProcedure;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentWitness;
use App\Modules\Consent\Signing\SigningSessionPresenter;

/** The ConsentSummary and Consent shapes of docs/dental-consent-api.md §8 and §12.1. Load ConsentDirectory::presentable first. */
final class ConsentPresenter
{
    /** @return array<string, mixed> */
    public static function summary(ConsentRecord $c): array
    {
        return [
            'id' => $c->id,
            'number' => $c->number,
            'kind' => $c->kind->value,
            'status' => $c->status->value,
            'patient' => ['id' => $c->patient_id, 'full_name' => $c->patient->full_name],
            'procedures_count' => (int) ($c->getAttribute('procedures_count') ?? $c->procedures->count()),
            'ga_consent_id' => $c->gaConsent?->id,
            'parent_id' => $c->parent_id,
            'created_at' => $c->created_at->toIso8601ZuluString(),
            'updated_at' => $c->updated_at->toIso8601ZuluString(),
            'signed_at' => $c->signed_at?->toIso8601ZuluString(),
        ];
    }

    /** @return array<string, mixed> */
    public static function consent(ConsentRecord $c): array
    {
        return [
            ...self::summary($c),
            'doctor' => ['id' => $c->doctor_id, 'name' => $c->doctor->name],
            'clinic' => ['id' => $c->clinic_id, 'name_ar' => $c->clinic->name_ar, 'name_en' => $c->clinic->name_en, 'timezone' => $c->clinic->timezone],
            'procedures' => $c->procedures->sortBy('ordinal')->map(fn (ConsentProcedure $p): array => [
                'procedure_id' => $p->procedure_id,
                'code' => $p->procedure->code,
                'name_ar' => $p->procedure->name_ar,
                'name_en' => $p->procedure->name_en,
                'template_id' => $p->templateVersion->template_id,
                'template_version_id' => $p->template_version_id,
                'version_no' => $p->templateVersion->version_no,
                'is_draft' => $p->templateVersion->status === TemplateVersionStatus::Draft,
                'placeholders' => (object) array_filter($p->placeholders, fn (?string $v): bool => $v !== null),
                // The doctor's answers as stored, and the version's field definitions, so a correction can offer both.
                'fields' => (object) ($p->fields ?? []),
                'template_fields' => TemplateFields::definitions($p->templateVersion->fields),
            ])->values()->all(),
            // A general consent: the template it was made from, the doctor's answers to its fields as stored and that
            // version's field definitions, so a correction can offer all three (null, {} and [] on other records).
            'general_template' => $c->generalTemplateVersion === null ? null : [
                'id' => $c->generalTemplateVersion->template_id,
                'code' => $c->generalTemplateVersion->template->code,
                'title_ar' => $c->generalTemplateVersion->template->title_ar,
                'title_en' => $c->generalTemplateVersion->template->title_en,
            ],
            'fields' => (object) ($c->fields ?? []),
            'template_fields' => TemplateFields::definitions($c->generalTemplateVersion?->fields),
            'local_anaesthesia' => $c->local_anaesthesia,
            'radiography' => $c->radiography,
            'ga_planned' => $c->episode->ga_planned,
            'is_minor' => $c->is_minor,
            'language_layout' => $c->language_layout->value,
            'department' => $c->department,
            'identity_source' => $c->identity_source?->value,
            'current_revision_no' => $c->currentRevision?->revision_no,
            'uses_draft_content' => $c->uses_draft_content,
            // §12.1: what finalisation and the lifecycle left on the record.
            'verification_code' => $c->verification_code,
            'pdf_sha256' => $c->pdf_sha256,
            'finalized_by' => $c->finalizer === null ? null : ['id' => $c->finalizer->id, 'name' => $c->finalizer->name],
            'withdrawn_at' => $c->withdrawn_at?->toIso8601ZuluString(),
            'superseded_at' => $c->superseded_at?->toIso8601ZuluString(),
            'supersedes_id' => $c->supersedes_id,
            'superseded_by_id' => $c->supersededBy?->id,
            'children' => $c->children->map(fn (ConsentRecord $child): array => [
                'id' => $child->id, 'number' => $child->number, 'kind' => $child->kind->value, 'status' => $child->status->value,
            ])->values()->all(),
            // §11.1: the optional witnesses, in the order they were added (no drawing: that is in the evidence or the PDF).
            'witnesses' => ConsentWitness::ofConsent($c->id)->get()->map(SigningSessionPresenter::witness(...))->values()->all(),
        ];
    }
}
