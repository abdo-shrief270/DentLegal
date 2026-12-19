<?php

declare(strict_types=1);

namespace App\Modules\Consent\Records;

use App\Modules\Consent\Enums\TemplateVersionStatus;
use App\Modules\Consent\Models\ConsentProcedure;
use App\Modules\Consent\Models\ConsentRecord;

/** The ConsentSummary and Consent shapes of docs/dental-consent-api.md §8. Load ConsentDirectory::presentable first. */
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
        ];
    }

    /** @return array<string, mixed> */
    public static function consent(ConsentRecord $c): array
    {
        return [
            ...self::summary($c),
            'doctor' => ['id' => $c->doctor_id, 'name' => $c->doctor->name],
            'clinic' => ['id' => $c->clinic_id, 'name_ar' => $c->clinic->name_ar, 'name_en' => $c->clinic->name_en],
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
            ])->values()->all(),
            'local_anaesthesia' => $c->local_anaesthesia,
            'radiography' => $c->radiography,
            'ga_planned' => $c->episode->ga_planned,
            'is_minor' => $c->is_minor,
            'language_layout' => $c->language_layout->value,
            'identity_source' => $c->identity_source?->value,
            'current_revision_no' => $c->currentRevision?->revision_no,
            'uses_draft_content' => $c->uses_draft_content,
            'signed_at' => $c->signed_at?->toIso8601ZuluString(),
        ];
    }
}
