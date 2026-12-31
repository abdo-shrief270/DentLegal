<?php

declare(strict_types=1);

namespace App\Modules\Consent\Composition;

use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Enums\TemplateStatus;
use App\Modules\Consent\Enums\TemplateVersionStatus;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Models\TemplateVersion;
use App\Support\Api\ApiException;
use App\Support\Api\FieldErrors;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Database\Eloquent\Collection;

/**
 * Picks the template version each part of a consent comes from (composer rules 1, 3 and 6). Read-only.
 *
 * A template is usable when it is `active`; a procedure, general or GA template must also be `selectable` (a
 * retired or hidden template is never picked). Its version is the current published one; a demo clinic falls back
 * to the latest draft when nothing is published, which watermarks the document.
 */
final class TemplateResolver
{
    public const MODULE_LA = 'MOD-LA-GENERAL';

    public const MODULE_RADIOGRAPHY = 'MOD-RAD-GENERAL';

    /** @var array<string, Procedure> */
    private array $procedures = [];

    /** The procedure's template. 0-based `index` names the offending field in errors. */
    public function forProcedure(string $procedureId, int $index, bool $demo): ResolvedVersion
    {
        $procedure = $this->procedure($procedureId);
        $field = "procedures.{$index}.procedure_id";
        if ($procedure === null) {
            FieldErrors::fail($field, 'procedure_not_selectable', 'هذا الإجراء غير متاح.');
        }
        $templates = $this->usable(TemplateKind::Procedure)->where('procedure_id', $procedure->id)->get();
        if ($templates->isEmpty()) {
            FieldErrors::fail($field, 'procedure_not_selectable', 'لا يوجد نموذج إقرار متاح لهذا الإجراء.');
        }

        return $this->pick($templates, $demo)
            ?? throw self::notPublished(['procedure_id' => $procedure->id]);
    }

    /** A general template the doctor picked (`kind = general`). */
    public function general(string $templateId, bool $demo): ResolvedVersion
    {
        $templates = $this->usable(TemplateKind::General)->whereKey($templateId)->get();
        if ($templates->isEmpty()) {
            FieldErrors::fail('general_template_id', 'template_not_selectable', 'اختر نموذج إقرار عام متاحًا.');
        }

        return $this->pick($templates, $demo) ?? throw self::notPublished(['template_id' => $templateId]);
    }

    /** The general LA or radiography module, by code. Modules are never selectable, so only `active` is required. */
    public function module(string $code, bool $demo): ResolvedVersion
    {
        $templates = ConsentTemplate::query()->where('code', $code)->where('kind', TemplateKind::Module->value)
            ->where('status', TemplateStatus::Active->value)->with('currentVersion.sections')->get();

        return $this->pick($templates, $demo) ?? throw self::notPublished(['template_code' => $code]);
    }

    /**
     * The GA template (rule 6): the one for the first procedure specialty that has one, else the general GA template
     * (no specialty). Within each step a published template wins; a demo clinic falls back to a draft. With several
     * general GA templates the first by code is used.
     *
     * @param  list<string>  $specialtyIds  in procedure order
     */
    public function ga(array $specialtyIds, bool $demo): ResolvedVersion
    {
        foreach (array_values(array_unique($specialtyIds)) as $specialtyId) {
            $found = $this->pick($this->usable(TemplateKind::Ga)->where('specialty_id', $specialtyId)->get(), $demo);
            if ($found !== null) {
                return $found;
            }
        }

        return $this->pick($this->usable(TemplateKind::Ga)->whereNull('specialty_id')->get(), $demo)
            ?? throw self::notPublished(['template_kind' => TemplateKind::Ga->value]);
    }

    /**
     * The withdrawal or addendum template (docs/dental-consent-api.md §12.3). Like modules these are never selectable,
     * so only `active` is required; a published one wins, first by code, and a demo clinic falls back to a draft.
     */
    public function linked(TemplateKind $kind, bool $demo): ResolvedVersion
    {
        $templates = ConsentTemplate::query()->where('kind', $kind->value)->where('status', TemplateStatus::Active->value)
            ->with('currentVersion.sections')->orderByRaw('current_version_id IS NULL')->orderBy('code')->orderBy('id')->get();

        return $this->pick($templates, $demo) ?? throw self::notPublished(['template_kind' => $kind->value]);
    }

    /** The active procedure of an active specialty, or null. */
    public function procedure(string $procedureId): ?Procedure
    {
        if (! isset($this->procedures[$procedureId])) {
            $found = Procedure::query()->select('procedures.*')
                ->join('dental_specialties', 'dental_specialties.id', '=', 'procedures.specialty_id')
                ->where('procedures.active', true)->where('dental_specialties.active', true)
                ->whereKey($procedureId)->first();
            if ($found === null) {
                return null;
            }
            $this->procedures[$procedureId] = $found;
        }

        return $this->procedures[$procedureId];
    }

    /** @return Builder<ConsentTemplate> Published templates first, then by code, so the choice is stable. */
    private function usable(TemplateKind $kind): Builder
    {
        return ConsentTemplate::query()->where('kind', $kind->value)
            ->where('status', TemplateStatus::Active->value)->where('selectable', true)
            ->with('currentVersion.sections')
            ->orderByRaw('current_version_id IS NULL')->orderBy('code')->orderBy('id');
    }

    /** @param Collection<int, ConsentTemplate> $templates */
    private function pick(Collection $templates, bool $demo): ?ResolvedVersion
    {
        foreach ($templates as $template) {
            if ($template->currentVersion !== null) {
                return new ResolvedVersion($template, $template->currentVersion);
            }
        }
        if (! $demo) {
            return null;
        }
        foreach ($templates as $template) {
            $draft = TemplateVersion::query()->where('template_id', $template->id)
                ->where('status', TemplateVersionStatus::Draft->value)->orderByDesc('version_no')->with('sections')->first();
            if ($draft !== null) {
                return new ResolvedVersion($template, $draft);
            }
        }

        return null;
    }

    /** @param array<string, string> $details */
    private static function notPublished(array $details): ApiException
    {
        return new ApiException(422, 'template_not_published', 'نموذج هذا الإقرار لم يُعتمد بعد.', $details);
    }
}
