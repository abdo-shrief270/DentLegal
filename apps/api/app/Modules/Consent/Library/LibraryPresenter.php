<?php

declare(strict_types=1);

namespace App\Modules\Consent\Library;

use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\DentalSpecialty;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Models\TemplateSection;
use App\Modules\Consent\Models\TemplateVersion;

/** The JSON shapes of docs/dental-consent-api.md §5 and §6. */
final class LibraryPresenter
{
    /** @return array<string, mixed> */
    public static function specialty(DentalSpecialty $s, bool $admin = false): array
    {
        $row = ['id' => $s->id, 'code' => $s->code, 'name_ar' => $s->name_ar, 'name_en' => $s->name_en, 'ordinal' => $s->ordinal];

        return $admin ? [...$row, 'active' => $s->active] : $row;
    }

    /**
     * The app's row carries `fields`, the `@field` definitions of the version the procedure's template opens with, so
     * the wizard can show them under the chosen procedure without another request; the admin row has none.
     *
     * @param  list<array<string, mixed>>  $fields
     * @return array<string, mixed>
     */
    public static function procedure(Procedure $p, ?string $templateId, bool $admin = false, array $fields = []): array
    {
        $row = [
            'id' => $p->id, 'specialty_id' => $p->specialty_id, 'code' => $p->code, 'name_ar' => $p->name_ar, 'name_en' => $p->name_en,
            'local_anaesthesia_default' => $p->local_anaesthesia_default, 'radiography_default' => $p->radiography_default,
            'template_id' => $templateId,
        ];

        return $admin ? [...$row, 'active' => $p->active] : [...$row, 'fields' => TemplateFields::definitions($fields)];
    }

    /** @return array<string, mixed> TemplateSummary, for the version the caller sees. */
    public static function summary(ConsentTemplate $t, ?TemplateVersion $shown): array
    {
        return [
            'id' => $t->id, 'code' => $t->code, 'kind' => $t->kind->value, 'specialty_id' => $t->specialty_id, 'procedure_id' => $t->procedure_id,
            'title_ar' => $t->title_ar, 'title_en' => $t->title_en,
            'current_version_no' => $shown?->version_no,
            'is_draft' => $shown !== null && $shown->id !== $t->current_version_id,
        ];
    }

    /**
     * The admin view of a template. `is_draft` keeps the app's meaning (the version shown, here the current one, is
     * not published); `has_draft` and `draft_version_id` tell whether a draft version exists. Load `latestDraft`.
     *
     * @return array<string, mixed>
     */
    public static function adminTemplate(ConsentTemplate $t): array
    {
        return [
            ...self::summary($t, $t->currentVersion),
            'selectable' => $t->selectable,
            'status' => $t->status->value,
            'current_version_id' => $t->current_version_id,
            'has_draft' => $t->latestDraft !== null,
            'draft_version_id' => $t->latestDraft?->id,
            'created_at' => $t->created_at?->toIso8601ZuluString(),
            'updated_at' => $t->updated_at?->toIso8601ZuluString(),
        ];
    }

    /** @return array<string, mixed> */
    public static function versionRow(TemplateVersion $v): array
    {
        return [
            'id' => $v->id, 'version_no' => $v->version_no, 'status' => $v->status->value,
            'published_at' => $v->published_at?->toIso8601ZuluString(),
        ];
    }

    /** @return array<string, mixed> */
    public static function adminVersionRow(TemplateVersion $v): array
    {
        return [
            ...self::versionRow($v),
            'template_id' => $v->template_id,
            'layout' => $v->layout->value,
            'clinical_reviewer' => $v->clinical_reviewer, 'legal_reviewer' => $v->legal_reviewer,
            'approved_on' => $v->approved_on?->toDateString(),
            'published_by' => $v->published_by,
            'content_hash' => $v->content_hash,
            'created_at' => $v->created_at?->toIso8601ZuluString(),
            'updated_at' => $v->updated_at?->toIso8601ZuluString(),
        ];
    }

    /** @return array<string, mixed> The version as the app sees it, with its ordered sections and its `@field` definitions. */
    public static function version(TemplateVersion $v): array
    {
        return [
            'id' => $v->id, 'version_no' => $v->version_no, 'status' => $v->status->value, 'layout' => $v->layout->value,
            'approved_on' => $v->approved_on?->toDateString(),
            'sections' => $v->sections->sortBy('ordinal')->map(fn (TemplateSection $s): array => self::section($s))->values()->all(),
            'fields' => TemplateFields::definitions($v->fields),
        ];
    }

    /** @return array<string, mixed> */
    public static function section(TemplateSection $s): array
    {
        return [
            'id' => $s->id, 'ordinal' => $s->ordinal, 'section_type' => $s->section_type->value, 'condition' => $s->condition->value,
            'dedupe_key' => $s->dedupe_key, 'body_ar' => $s->body_ar, 'body_en' => $s->body_en, 'edit_policy' => $s->edit_policy->value,
            'mandatory' => $s->mandatory, 'review_on_change' => $s->review_on_change,
        ];
    }
}
