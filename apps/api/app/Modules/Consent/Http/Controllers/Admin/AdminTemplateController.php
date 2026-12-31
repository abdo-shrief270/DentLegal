<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers\Admin;

use App\Modules\Consent\Enums\EditPolicy;
use App\Modules\Consent\Enums\LanguageLayout;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Enums\TemplateStatus;
use App\Modules\Consent\Enums\TemplateVersionStatus;
use App\Modules\Consent\Http\Controllers\LibraryController;
use App\Modules\Consent\Library\ContentRules;
use App\Modules\Consent\Library\Import\ImportReport;
use App\Modules\Consent\Library\Import\TemplateFileParser;
use App\Modules\Consent\Library\Import\TemplateImporter;
use App\Modules\Consent\Library\LibraryPresenter;
use App\Modules\Consent\Library\SectionData;
use App\Modules\Consent\Library\TemplateFields;
use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\DentalSpecialty;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Models\TemplateVersion;
use App\Modules\Consent\Support\ValidationMessages;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use App\Support\Api\FieldErrors;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\UploadedFile;
use Illuminate\Validation\Rule;

/**
 * Template administration (docs/dental-consent-api.md §6, plan C3.1–C3.4): templates, their versions and sections,
 * publishing with both reviewers, and the file import. The database freezes published versions; this controller
 * reports the same rules as clean errors before the database has to.
 */
final class AdminTemplateController
{
    public function __construct(private readonly TemplateLibrary $library) {}

    public function index(Request $request): JsonResponse
    {
        $data = $request->validate([
            'kind' => ['sometimes', 'nullable', Rule::enum(TemplateKind::class)],
            'specialty_id' => ['sometimes', 'nullable', 'uuid'],
            'status' => ['sometimes', 'nullable', Rule::enum(TemplateStatus::class)],
            'q' => ['sometimes', 'nullable', 'string', 'max:100'],
            'per_page' => ['sometimes', 'integer', 'min:1', 'max:200'],
        ], ValidationMessages::with());
        $page = ConsentTemplate::query()->with(['currentVersion', 'latestVersion', 'latestDraft'])
            ->when($data['kind'] ?? null, fn (Builder $q, string $v) => $q->where('kind', $v))
            ->when($data['specialty_id'] ?? null, fn (Builder $q, string $v) => $q->where('specialty_id', $v))
            ->when($data['status'] ?? null, fn (Builder $q, string $v) => $q->where('status', $v))
            ->when($data['q'] ?? null, fn (Builder $q, string $term) => LibraryController::search($q, $term))
            ->orderBy('code')->orderBy('id')
            ->cursorPaginate((int) ($data['per_page'] ?? 50));

        return response()->json([
            'data' => collect($page->items())->map(fn (ConsentTemplate $t): array => [
                ...LibraryPresenter::adminTemplate($t),
                'latest_version' => $t->latestVersion === null ? null : LibraryPresenter::versionRow($t->latestVersion),
            ])->values(),
            'meta' => ['next_cursor' => $page->nextCursor()?->encode()],
        ]);
    }

    public function store(Request $request): JsonResponse
    {
        $data = $request->validate([
            'code' => ['required', 'string', 'regex:/^[A-Z0-9][A-Z0-9._-]{1,79}$/', Rule::unique('consent_templates', 'code')],
            'kind' => ['required', Rule::enum(TemplateKind::class)],
            'specialty_id' => ['sometimes', 'nullable', 'uuid', Rule::exists('dental_specialties', 'id')],
            'procedure_id' => ['sometimes', 'nullable', 'uuid', Rule::exists('procedures', 'id')],
            'title_ar' => ['required', 'string', 'min:2', 'max:200'],
            'title_en' => ['required', 'string', 'min:2', 'max:200'],
            'selectable' => ['sometimes', 'boolean'],
            'layout' => ['sometimes', Rule::enum(LanguageLayout::class)],
        ], ValidationMessages::with());
        $kind = TemplateKind::from($data['kind']);
        $selectable = (bool) ($data['selectable'] ?? ! $kind->neverSelectable());
        $procedure = isset($data['procedure_id']) ? Procedure::query()->findOrFail($data['procedure_id']) : null;
        $specialtyId = $data['specialty_id'] ?? $procedure?->specialty_id;
        $this->checkTemplate($kind, $data['code'], $data['title_ar'], $data['title_en'], $selectable, $procedure, $specialtyId);

        $template = $this->library->create([
            'code' => $data['code'], 'kind' => $kind, 'specialty_id' => $specialtyId, 'procedure_id' => $procedure?->id,
            'title_ar' => $data['title_ar'], 'title_en' => $data['title_en'], 'selectable' => $selectable,
        ], isset($data['layout']) ? LanguageLayout::from($data['layout']) : LanguageLayout::SideBySide);

        return response()->json(['data' => $this->detail($template)], 201);
    }

    public function show(ConsentTemplate $template): JsonResponse
    {
        return response()->json(['data' => $this->detail($template)]);
    }

    public function update(Request $request, ConsentTemplate $template): JsonResponse
    {
        $data = $request->validate([
            'title_ar' => ['sometimes', 'string', 'min:2', 'max:200'],
            'title_en' => ['sometimes', 'string', 'min:2', 'max:200'],
            'selectable' => ['sometimes', 'boolean'],
        ], ValidationMessages::with());
        $this->checkTemplate(
            $template->kind, $template->code, $data['title_ar'] ?? $template->title_ar, $data['title_en'] ?? $template->title_en,
            (bool) ($data['selectable'] ?? $template->selectable), $template->procedure, $template->specialty_id,
        );
        $template->update($data);

        return response()->json(['data' => $this->detail($template)]);
    }

    public function retire(ConsentTemplate $template): JsonResponse
    {
        return response()->json(['data' => $this->detail($this->library->retire($template))]);
    }

    public function newVersion(ConsentTemplate $template): JsonResponse
    {
        return response()->json(['data' => $this->version($this->library->newVersion($template))], 201);
    }

    public function showVersion(TemplateVersion $templateVersion): JsonResponse
    {
        return response()->json(['data' => $this->version($templateVersion)]);
    }

    public function replaceSections(Request $request, TemplateVersion $templateVersion): JsonResponse
    {
        if ($templateVersion->status !== TemplateVersionStatus::Draft) {
            throw TemplateLibrary::notDraft();
        }
        $data = $request->validate([
            'layout' => ['sometimes', Rule::enum(LanguageLayout::class)],
            'sections' => ['present', 'array', 'max:80'],
            'sections.*' => ['array'],
            'sections.*.section_type' => ['required', Rule::enum(SectionType::class)],
            'sections.*.condition' => ['sometimes', Rule::enum(SectionCondition::class)],
            'sections.*.dedupe_key' => ['sometimes', 'nullable', 'string', 'regex:/^[a-z0-9][a-z0-9._-]{0,79}$/'],
            'sections.*.edit_policy' => ['sometimes', Rule::enum(EditPolicy::class)],
            'sections.*.mandatory' => ['sometimes', 'boolean'],
            'sections.*.review_on_change' => ['sometimes', 'boolean'],
            'sections.*.body_ar' => ['required', 'string', 'max:20000'],
            'sections.*.body_en' => ['required', 'string', 'max:20000'],
        ], ValidationMessages::with());

        $kind = $templateVersion->template()->firstOrFail()->kind;
        $sections = [];
        $errors = FieldErrors::make();
        $warnings = [];
        foreach (array_values($data['sections']) as $i => $row) {
            $section = new SectionData(
                SectionType::from($row['section_type']),
                SectionCondition::from($row['condition'] ?? SectionCondition::Always->value),
                ($row['dedupe_key'] ?? null) ?: null,
                EditPolicy::from($row['edit_policy'] ?? EditPolicy::Locked->value),
                (bool) ($row['mandatory'] ?? false),
                (bool) ($row['review_on_change'] ?? false),
                self::normalise($row['body_ar']),
                self::normalise($row['body_en']),
            );
            foreach (['ar' => $section->bodyAr, 'en' => $section->bodyEn] as $lang => $body) {
                $checks = ContentRules::body($body, $lang);
                foreach ($checks['errors'] as $e) {
                    $errors->add("sections.{$i}.body_{$lang}", $e['code'], $e['message'].' (السطر '.($e['line'] + 1).')');
                }
                foreach ($checks['warnings'] as $w) {
                    $warnings[] = ['field' => "sections.{$i}.body_{$lang}", 'message' => $w['message']];
                }
            }
            $rules = ContentRules::section($kind, $section->type, $section->condition, $section->bodyAr, $section->bodyEn);
            foreach ($rules['errors'] as $e) {
                $errors->add("sections.{$i}.condition", $e['code'], $e['message']);
            }
            foreach ($rules['warnings'] as $message) {
                $warnings[] = ['field' => "sections.{$i}", 'message' => $message];
            }
            $sections[] = $section;
        }
        $errors->throwIfAny();

        $templateVersion = $this->library->replaceSections($templateVersion, $sections, isset($data['layout']) ? LanguageLayout::from($data['layout']) : null);

        return response()->json(['data' => $this->version($templateVersion), 'meta' => ['warnings' => $warnings]]);
    }

    public function publish(Request $request, TemplateVersion $templateVersion): JsonResponse
    {
        if ($templateVersion->status !== TemplateVersionStatus::Draft) {
            throw TemplateLibrary::notDraft();
        }
        $missing = array_values(array_filter(
            ['clinical_reviewer', 'legal_reviewer', 'approved_on'],
            fn (string $field): bool => trim((string) (is_scalar($request->input($field)) ? $request->input($field) : '')) === '',
        ));
        if ($missing !== []) {
            throw new ApiException(422, 'publish_requires_reviewers', 'الاعتماد يتطلب اسمي المراجعَين السريري والقانوني وتاريخ الاعتماد.', ['missing' => $missing]);
        }
        $data = $request->validate([
            'clinical_reviewer' => ['required', 'string', 'min:2', 'max:160'],
            'legal_reviewer' => ['required', 'string', 'min:2', 'max:160'],
            'approved_on' => ['required', 'date_format:Y-m-d', 'before_or_equal:today'],
        ], ValidationMessages::with());
        /** @var User $admin */
        $admin = $request->user();
        $templateVersion = $this->library->publish($templateVersion, trim($data['clinical_reviewer']), trim($data['legal_reviewer']), $data['approved_on'], $admin);

        return response()->json(['data' => $this->version($templateVersion)]);
    }

    public function import(Request $request, TemplateImporter $importer): JsonResponse
    {
        $request->validate([
            'file' => ['required_without:text', 'file', 'max:'.(int) (TemplateFileParser::MAX_BYTES / 1024)],
            'text' => ['required_without:file', 'string', 'max:'.TemplateFileParser::MAX_BYTES],
            'dry_run' => ['sometimes', 'boolean'],
        ], ValidationMessages::with());
        $file = $request->file('file');
        $text = $file instanceof UploadedFile ? (string) $file->get() : (string) $request->input('text');
        $dryRun = $request->boolean('dry_run');

        $report = $importer->import($text, $dryRun);
        if (! $report->ok()) {
            throw new ApiException(422, 'template_import_invalid', 'ملف النموذج غير صالح.', ['errors' => $report->errors, 'warnings' => $report->warnings]);
        }

        return response()->json(['data' => self::importResult($report, $dryRun)], ! $dryRun && $report->created ? 201 : 200);
    }

    /** @return array<string, mixed> */
    private static function importResult(ImportReport $report, bool $dryRun): array
    {
        return [
            'template_id' => $report->templateId, 'version_id' => $report->versionId, 'code' => $report->template?->code,
            'created' => ! $dryRun && $report->created, 'dry_run' => $dryRun, 'warnings' => $report->warnings,
        ];
    }

    /** Kind, code and titles follow §6.2; links follow the catalogue (radiology holds modules only). */
    private function checkTemplate(TemplateKind $kind, string $code, string $titleAr, string $titleEn, bool $selectable, ?Procedure $procedure, ?string $specialtyId): void
    {
        $errors = FieldErrors::make();
        foreach (ContentRules::template($kind, $code, $titleAr, $titleEn, $selectable, $procedure !== null) as $problem) {
            $errors->add($problem['field'] === 'procedure' ? 'procedure_id' : $problem['field'], $problem['code'], $problem['message']);
        }
        if ($procedure !== null && $specialtyId !== null && $procedure->specialty_id !== $specialtyId) {
            $errors->add('procedure_id', 'procedure_other_specialty', 'الإجراء يتبع تخصصًا آخر.');
        }
        if ($specialtyId !== null && $kind !== TemplateKind::Module
            && DentalSpecialty::query()->whereKey($specialtyId)->value('code') === TemplateImporter::MODULES_ONLY_SPECIALTY) {
            $errors->add('specialty_id', 'modules_only_specialty', 'تخصص الأشعة يضم الوحدات فقط.');
        }
        $errors->throwIfAny();
    }

    /** @return array<string, mixed> */
    private function detail(ConsentTemplate $template): array
    {
        $template->load(['currentVersion', 'latestDraft', 'versions' => fn ($q) => $q->withCount('sections')->orderByDesc('version_no')]);

        return [
            ...LibraryPresenter::adminTemplate($template),
            'versions' => $template->versions->map(fn (TemplateVersion $v): array => [
                ...LibraryPresenter::adminVersionRow($v), 'sections_count' => (int) $v->getAttribute('sections_count'),
            ])->values()->all(),
        ];
    }

    /** @return array<string, mixed> */
    private function version(TemplateVersion $version): array
    {
        $version->refresh()->load(['sections', 'template']);

        return [
            ...LibraryPresenter::adminVersionRow($version),
            'template' => LibraryPresenter::summary($version->template, $version),
            'sections' => $version->sections->sortBy('ordinal')->map(fn ($s): array => LibraryPresenter::section($s))->values()->all(),
            // Read-only here: fields are written by the template file importer.
            'fields' => TemplateFields::definitions($version->fields),
        ];
    }

    /** Line endings unified and the text trimmed, as the importer stores it. */
    private static function normalise(string $text): string
    {
        return trim(str_replace(["\r\n", "\r"], "\n", $text));
    }
}
