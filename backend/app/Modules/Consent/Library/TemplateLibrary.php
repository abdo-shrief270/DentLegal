<?php

declare(strict_types=1);

namespace App\Modules\Consent\Library;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\LanguageLayout;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Enums\TemplateStatus;
use App\Modules\Consent\Enums\TemplateVersionStatus;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\TemplateSection;
use App\Modules\Consent\Models\TemplateVersion;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;

/**
 * The life of a library template (DENTAL_CONSENT_PLAN.md §4.2, §6.6): a template starts with draft version 1, drafts
 * are edited freely, publishing freezes a version (the database enforces it) and archives the one before it.
 */
final class TemplateLibrary
{
    public function __construct(private readonly AuditLogger $audit) {}

    /**
     * Creates the template with an empty draft version 1. A module, withdrawal or addendum template is never selectable.
     *
     * @param  array{code: string, kind: TemplateKind, specialty_id: ?string, procedure_id: ?string, title_ar: string, title_en: string, selectable: bool}  $attributes
     */
    public function create(array $attributes, LanguageLayout $layout = LanguageLayout::SideBySide): ConsentTemplate
    {
        return DB::transaction(function () use ($attributes, $layout): ConsentTemplate {
            $template = ConsentTemplate::query()->create([
                ...$attributes,
                'selectable' => ! $attributes['kind']->neverSelectable() && $attributes['selectable'],
                'status' => TemplateStatus::Active,
            ]);
            $template->versions()->create(['version_no' => 1, 'status' => TemplateVersionStatus::Draft, 'layout' => $layout]);
            $this->audit->record('dc.template_created', null, $template, ['code' => $template->code, 'kind' => $template->kind->value]);

            return $template;
        });
    }

    /** A new draft copied from the latest version. Only one draft at a time, so edits never fork. */
    public function newVersion(ConsentTemplate $template): TemplateVersion
    {
        return DB::transaction(function () use ($template): TemplateVersion {
            $template = ConsentTemplate::query()->lockForUpdate()->findOrFail($template->id);
            if ($template->status === TemplateStatus::Retired) {
                throw self::retired();
            }
            $latest = $template->versions()->with('sections')->orderByDesc('version_no')->first();
            if ($latest?->status === TemplateVersionStatus::Draft) {
                throw new ApiException(409, 'version_draft_exists', 'يوجد إصدار مسودة لهذا النموذج بالفعل.', ['version_id' => $latest->id]);
            }
            $version = $template->versions()->create([
                'version_no' => ($latest->version_no ?? 0) + 1,
                'status' => TemplateVersionStatus::Draft,
                'layout' => $latest->layout ?? LanguageLayout::SideBySide,
                'fields' => $latest->fields ?? [],
            ]);
            if ($latest !== null) {
                $this->writeSections($version, $latest->sections->sortBy('ordinal')->map(fn (TemplateSection $s) => SectionData::fromModel($s))->values()->all());
            }
            $this->audit->record('dc.template_version_created', null, $version, ['template_id' => $template->id, 'version_no' => $version->version_no]);

            return $version;
        });
    }

    /**
     * Replaces the whole ordered section list of a draft, and its `@field` definitions when [fields] is given (the
     * importer does; the portal's editor keeps them as they are).
     *
     * @param  list<SectionData>  $sections
     * @param  list<array<string, mixed>>|null  $fields
     */
    public function replaceSections(TemplateVersion $version, array $sections, ?LanguageLayout $layout = null, ?array $fields = null): TemplateVersion
    {
        try {
            return DB::transaction(function () use ($version, $sections, $layout, $fields): TemplateVersion {
                $version = TemplateVersion::query()->lockForUpdate()->findOrFail($version->id);
                if ($version->status !== TemplateVersionStatus::Draft) {
                    throw self::notDraft();
                }
                if ($layout !== null && $layout !== $version->layout) {
                    $version->update(['layout' => $layout]);
                }
                if ($fields !== null && $fields !== $version->fields) {
                    $version->update(['fields' => $fields]);
                }
                $version->sections()->delete();
                $this->writeSections($version, $sections);
                $version->touch();
                $this->audit->record('dc.template_sections_replaced', null, $version, ['sections' => count($sections)]);

                return $version;
            });
        } catch (QueryException $e) {
            // The database trigger is the last line: a version published meanwhile is reported the same way.
            throw str_contains($e->getMessage(), 'immutable') ? self::notDraft() : $e;
        }
    }

    /** Publishes a draft: both reviewers and the approval date, the content hash, and the previous version archived. */
    public function publish(TemplateVersion $version, string $clinicalReviewer, string $legalReviewer, string $approvedOn, User $by): TemplateVersion
    {
        try {
            return DB::transaction(function () use ($version, $clinicalReviewer, $legalReviewer, $approvedOn, $by): TemplateVersion {
                $template = ConsentTemplate::query()->lockForUpdate()->findOrFail($version->template_id);
                $version = TemplateVersion::query()->lockForUpdate()->findOrFail($version->id);
                if ($version->status !== TemplateVersionStatus::Draft) {
                    throw self::notDraft();
                }
                if ($template->status === TemplateStatus::Retired) {
                    throw self::retired();
                }
                $sections = $version->sections()->orderBy('ordinal')->get();
                if ($sections->isEmpty()) {
                    throw new ApiException(422, 'version_empty', 'لا يمكن اعتماد إصدار بلا أقسام.');
                }

                TemplateVersion::query()->where('template_id', $template->id)->where('status', TemplateVersionStatus::Published->value)
                    ->get()->each(fn (TemplateVersion $old) => $old->update(['status' => TemplateVersionStatus::Archived]));
                $version->update([
                    'status' => TemplateVersionStatus::Published,
                    'clinical_reviewer' => $clinicalReviewer,
                    'legal_reviewer' => $legalReviewer,
                    'approved_on' => $approvedOn,
                    'published_by' => $by->id,
                    'published_at' => now(),
                    'content_hash' => self::contentHash($sections->map(fn (TemplateSection $s) => SectionData::fromModel($s))->values()->all(), TemplateFields::definitions($version->fields)),
                ]);
                $previous = $template->current_version_id;
                $template->update(['current_version_id' => $version->id]);
                $this->audit->record('dc.template_published', $by, $version, [
                    'template_id' => $template->id, 'version_no' => $version->version_no, 'previous_version_id' => $previous,
                ]);

                return $version;
            });
        } catch (QueryException $e) {
            throw str_contains($e->getMessage(), 'immutable') ? self::notDraft() : $e;
        }
    }

    /** Hides the template from selection. Records already signed on it are untouched. */
    public function retire(ConsentTemplate $template): ConsentTemplate
    {
        if ($template->status !== TemplateStatus::Retired) {
            $template->update(['status' => TemplateStatus::Retired]);
            $this->audit->record('dc.template_retired', null, $template, ['code' => $template->code]);
        }

        return $template;
    }

    /**
     * sha256 of the canonical JSON of the ordered sections, followed by the `@field` definitions when there are any (a
     * version without fields hashes as it always has).
     *
     * @param  list<SectionData>  $sections
     * @param  list<array<string, mixed>>  $fields
     */
    public static function contentHash(array $sections, array $fields = []): string
    {
        $canonical = array_map(fn (SectionData $s, int $i): array => $s->canonical($i + 1), $sections, array_keys($sections));
        if ($fields !== []) {
            $canonical = ['sections' => $canonical, 'fields' => $fields];
        }

        return hash('sha256', json_encode($canonical, JSON_UNESCAPED_UNICODE | JSON_UNESCAPED_SLASHES | JSON_THROW_ON_ERROR));
    }

    public static function notDraft(): ApiException
    {
        return new ApiException(409, 'version_not_draft', 'هذا الإصدار معتمد أو مؤرشف ولا يمكن تعديله. أنشئ إصدارًا جديدًا.');
    }

    public static function retired(): ApiException
    {
        return new ApiException(409, 'template_retired', 'هذا النموذج موقوف.');
    }

    /** @param list<SectionData> $sections */
    private function writeSections(TemplateVersion $version, array $sections): void
    {
        $now = now();
        $rows = [];
        foreach ($sections as $i => $s) {
            $rows[] = [
                'id' => (string) Str::uuid7(), 'version_id' => $version->id, 'ordinal' => $i + 1,
                'section_type' => $s->type->value, 'condition' => $s->condition->value, 'dedupe_key' => $s->dedupeKey,
                'edit_policy' => $s->editPolicy->value, 'mandatory' => $s->mandatory, 'review_on_change' => $s->reviewOnChange,
                'body_ar' => $s->bodyAr, 'body_en' => $s->bodyEn, 'created_at' => $now, 'updated_at' => $now,
            ];
        }
        if ($rows !== []) {
            TemplateSection::query()->insert($rows);
        }
    }
}
