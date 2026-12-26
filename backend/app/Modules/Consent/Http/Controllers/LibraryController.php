<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Enums\TemplateStatus;
use App\Modules\Consent\Enums\TemplateVersionStatus;
use App\Modules\Consent\Library\LibraryPresenter;
use App\Modules\Consent\Library\TemplateFields;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\DentalSpecialty;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Models\TemplateVersion;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Consent\Support\CursorMeta;
use App\Modules\Consent\Support\ValidationMessages;
use App\Support\Api\ApiException;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * The template library as the app reads it (docs/dental-consent-api.md §5). Only selectable, active templates with a
 * published current version are offered; a demo clinic (`X-Clinic-Id`) also sees drafts, flagged `is_draft`, and
 * uses a template's published version when it has one. Modules are composed in by the server and never listed.
 */
final class LibraryController
{
    public function specialties(): JsonResponse
    {
        $rows = DentalSpecialty::query()->where('active', true)->orderBy('ordinal')->orderBy('code')->get();

        return response()->json(['data' => $rows->map(fn (DentalSpecialty $s): array => LibraryPresenter::specialty($s))->values()]);
    }

    public function procedures(Request $request): JsonResponse
    {
        $request->validate(['specialty_id' => ['sometimes', 'nullable', 'uuid']], ValidationMessages::with());
        $procedures = Procedure::query()->select('procedures.*')
            ->join('dental_specialties', 'dental_specialties.id', '=', 'procedures.specialty_id')
            ->where('procedures.active', true)->where('dental_specialties.active', true)
            ->when($request->query('specialty_id'), fn (Builder $q, mixed $id) => $q->where('procedures.specialty_id', $id))
            ->orderBy('dental_specialties.ordinal')->orderBy('procedures.code')->get();

        // The template a procedure opens: a published one first, then (demo clinics only) a draft. Its fields come from
        // that same version, the one a consent would be composed from.
        $demo = $this->isDemo($request);
        $templates = $this->visible($demo)->where('kind', TemplateKind::Procedure->value)
            ->whereIn('procedure_id', $procedures->pluck('id'))
            ->with(['currentVersion:id,fields', ...$demo ? ['latestDraft:id,template_id,version_no,fields'] : []])
            ->orderByRaw('current_version_id IS NULL')->orderBy('code')->get(['id', 'procedure_id', 'current_version_id', 'code']);
        $byProcedure = [];
        foreach ($templates as $t) {
            $byProcedure[(string) $t->procedure_id] ??= [$t->id, ($t->currentVersion ?? ($demo ? $t->latestDraft : null))->fields ?? []];
        }

        return response()->json(['data' => $procedures->map(fn (Procedure $p): array => LibraryPresenter::procedure(
            $p, $byProcedure[$p->id][0] ?? null, fields: $byProcedure[$p->id][1] ?? [],
        ))->values()]);
    }

    public function templates(Request $request): JsonResponse
    {
        $data = $request->validate([
            'kind' => ['sometimes', 'nullable', 'in:procedure,general,ga'],
            'specialty_id' => ['sometimes', 'nullable', 'uuid'],
            'q' => ['sometimes', 'nullable', 'string', 'max:100'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:100'],
        ], ValidationMessages::with());
        $page = $this->visible($this->isDemo($request))->with(['currentVersion', 'latestDraft'])
            ->when($data['kind'] ?? null, fn (Builder $q, string $kind) => $q->where('kind', $kind))
            ->when($data['specialty_id'] ?? null, fn (Builder $q, string $id) => $q->where('specialty_id', $id))
            ->when($data['q'] ?? null, fn (Builder $q, string $term) => self::search($q, $term))
            ->orderBy('code')->orderBy('id')
            ->cursorPaginate((int) ($data['per_page'] ?? 50));

        return response()->json([
            // With the shown version's `@field` definitions, so the wizard can ask a general template's fields at once.
            'data' => collect($page->items())->map(fn (ConsentTemplate $t): array => [
                ...LibraryPresenter::summary($t, $t->currentVersion ?? $t->latestDraft),
                'fields' => TemplateFields::definitions(($t->currentVersion ?? $t->latestDraft)?->fields),
            ])->values(),
            'meta' => CursorMeta::of($page),
        ]);
    }

    public function show(Request $request, ConsentTemplate $template): JsonResponse
    {
        $version = $this->shownVersion($request, $template);
        $version->load('sections');

        return response()->json(['data' => [...LibraryPresenter::summary($template, $version), 'version' => LibraryPresenter::version($version)]]);
    }

    public function versions(Request $request, ConsentTemplate $template): JsonResponse
    {
        $demo = $this->isDemo($request);
        $this->shownVersion($request, $template);
        $versions = $template->versions()
            ->when(! $demo, fn (Builder $q) => $q->where('status', '!=', TemplateVersionStatus::Draft->value))
            ->orderByDesc('version_no')->get();

        return response()->json(['data' => $versions->map(fn (TemplateVersion $v): array => LibraryPresenter::versionRow($v))->values()]);
    }

    /** The version the caller sees; 404 for templates that are never offered, 409 for one not published yet. */
    private function shownVersion(Request $request, ConsentTemplate $template): TemplateVersion
    {
        if ($template->kind === TemplateKind::Module || ! $template->selectable || $template->status !== TemplateStatus::Active) {
            throw new ApiException(404, 'not_found', 'العنصر المطلوب غير موجود.');
        }
        $version = $template->currentVersion ?? ($this->isDemo($request) ? $template->latestDraft : null);
        if ($version === null) {
            throw new ApiException(409, 'template_not_published', 'هذا النموذج لم يُعتمد بعد.');
        }

        return $version;
    }

    /** @return Builder<ConsentTemplate> */
    private function visible(bool $demo): Builder
    {
        return ConsentTemplate::query()
            ->where('status', TemplateStatus::Active->value)->where('selectable', true)->where('kind', '!=', TemplateKind::Module->value)
            ->where(fn (Builder $q) => $q->whereNotNull('current_version_id')
                ->when($demo, fn (Builder $q) => $q->orWhereHas('versions', fn (Builder $v) => $v->where('status', TemplateVersionStatus::Draft->value))));
    }

    private function isDemo(Request $request): bool
    {
        $clinicId = ConsentScope::from($request)->clinicId;

        return $clinicId !== null && Clinic::query()->whereKey($clinicId)->where('is_demo', true)->exists();
    }

    /**
     * @param  Builder<ConsentTemplate>  $q
     * @return Builder<ConsentTemplate>
     */
    public static function search(Builder $q, string $term): Builder
    {
        $like = '%'.addcslashes($term, '\\%_').'%';

        return $q->where(fn (Builder $w) => $w->where('title_ar', 'ilike', $like)->orWhere('title_en', 'ilike', $like)->orWhere('code', 'ilike', $like));
    }
}
