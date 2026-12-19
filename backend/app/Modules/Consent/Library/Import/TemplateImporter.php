<?php

declare(strict_types=1);

namespace App\Modules\Consent\Library\Import;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Enums\TemplateStatus;
use App\Modules\Consent\Enums\TemplateVersionStatus;
use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\DentalSpecialty;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Models\TemplateVersion;
use Illuminate\Support\Facades\DB;

/**
 * The loader of C3.4: checks a template file against the library and stores it as a **draft** version.
 *
 * A new code creates the template with draft version 1. For an existing template, the latest version is replaced
 * when it is still a draft, otherwise a new draft is added after it. Published and archived versions are never
 * touched, and the template's own fields (titles, specialty, procedure) only change while nothing is published yet.
 */
final class TemplateImporter
{
    /** Radiology holds modules only (plan Q-C4). */
    public const MODULES_ONLY_SPECIALTY = 'radiology';

    public function __construct(
        private readonly TemplateFileParser $parser,
        private readonly TemplateLibrary $library,
        private readonly AuditLogger $audit,
    ) {}

    /** Validates only: the same checks as import(), without writing anything. */
    public function validate(string $text): ImportReport
    {
        $report = new ImportReport;
        $this->check($text, $report);
        $report->sort();

        return $report;
    }

    public function import(string $text, bool $dryRun = false): ImportReport
    {
        $report = new ImportReport;
        $resolved = $this->check($text, $report);
        if ($resolved === null || $dryRun || ! $report->ok()) {
            $report->sort();

            return $report;
        }
        [$parsed, $specialty, $procedure, $existing] = $resolved;

        DB::transaction(function () use ($parsed, $specialty, $procedure, $existing, $report): void {
            if ($existing === null) {
                $template = $this->library->create([
                    'code' => $parsed->code, 'kind' => $parsed->kind, 'specialty_id' => $specialty?->id, 'procedure_id' => $procedure?->id,
                    'title_ar' => $parsed->titleAr, 'title_en' => $parsed->titleEn, 'selectable' => $parsed->selectable,
                ], $parsed->layout);
                $draft = $template->versions()->firstOrFail();
                $report->created = true;
            } else {
                $template = ConsentTemplate::query()->lockForUpdate()->findOrFail($existing->id);
                if ($template->current_version_id === null) {
                    $template->update([
                        'title_ar' => $parsed->titleAr, 'title_en' => $parsed->titleEn,
                        'specialty_id' => $specialty?->id, 'procedure_id' => $procedure?->id,
                    ]);
                }
                $latest = $template->versions()->orderByDesc('version_no')->first();
                $draft = $latest?->status === TemplateVersionStatus::Draft ? $latest : $this->library->newVersion($template);
            }
            $this->library->replaceSections($draft, $parsed->sections, $parsed->layout);
            $this->audit->record('dc.template_imported', null, $draft, ['code' => $template->code, 'version_no' => $draft->version_no]);
            $report->templateId = $template->id;
            $report->versionId = $draft->id;
        });
        $report->sort();

        return $report;
    }

    /** @return array{0: ParsedTemplate, 1: ?DentalSpecialty, 2: ?Procedure, 3: ?ConsentTemplate}|null */
    private function check(string $text, ImportReport $report): ?array
    {
        $parsed = $this->parser->parse($text, $report);
        $report->template = $parsed;
        if ($parsed === null) {
            return null;
        }

        $specialty = null;
        if ($parsed->specialtyCode !== null) {
            $specialty = DentalSpecialty::query()->where('code', $parsed->specialtyCode)->first();
            if ($specialty === null) {
                $report->error($parsed->line('specialty'), "No specialty has the code \"{$parsed->specialtyCode}\".");
            } elseif ($specialty->code === self::MODULES_ONLY_SPECIALTY && $parsed->kind !== TemplateKind::Module) {
                $report->error($parsed->line('specialty'), 'Radiology holds modules only.');
            }
        }
        $procedure = null;
        if ($parsed->procedureCode !== null) {
            $procedure = Procedure::query()->where('code', $parsed->procedureCode)->first();
            if ($procedure === null) {
                $report->error($parsed->line('procedure'), "No procedure has the code \"{$parsed->procedureCode}\".");
            } elseif ($specialty !== null && $procedure->specialty_id !== $specialty->id) {
                $report->error($parsed->line('procedure'), "The procedure \"{$procedure->code}\" belongs to another specialty.");
            }
        }

        $existing = ConsentTemplate::query()->where('code', $parsed->code)->first();
        if ($existing !== null) {
            $at = $parsed->line('code');
            if ($existing->kind !== $parsed->kind) {
                $report->error($parsed->line('kind'), "The template {$parsed->code} already exists with kind {$existing->kind->value}.");
            }
            if ($existing->status === TemplateStatus::Retired) {
                $report->error($at, "The template {$parsed->code} is retired.");
            }
            if ($existing->current_version_id !== null) {
                if ($existing->specialty_id !== $specialty?->id || $existing->procedure_id !== $procedure?->id) {
                    $report->error($at, "The template {$parsed->code} is published; its specialty and procedure can't change by import.");
                }
                if ($existing->title_ar !== $parsed->titleAr || $existing->title_en !== $parsed->titleEn) {
                    $report->warning($parsed->line('title_ar'), 'The template is published: its titles are kept; change them in the portal.');
                }
            }
            $report->templateId = $existing->id;
            $latest = TemplateVersion::query()->where('template_id', $existing->id)->orderByDesc('version_no')->first();
            $report->warning($at, $latest?->status === TemplateVersionStatus::Draft
                ? "Will replace the sections of draft version {$latest->version_no}."
                : 'Will add a new draft version after version '.($latest->version_no ?? 0).'.');
        }

        return [$parsed, $specialty, $procedure, $existing];
    }
}
