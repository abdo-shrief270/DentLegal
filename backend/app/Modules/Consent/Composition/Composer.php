<?php

declare(strict_types=1);

namespace App\Modules\Consent\Composition;

use App\Modules\Consent\Enums\ConsentKind;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Library\ContentRules;
use App\Modules\Consent\Models\TemplateSection;

/**
 * Builds the content of a consent from the library (docs/dental-consent-api.md §8, composer rules 1–7; plan §6.3).
 * It writes nothing and depends only on its input and the template versions it is given; the same input over the
 * same library gives the same blocks.
 *
 * Each section of a used version lands in one bucket:
 * - **procedure** (`p<n>.s<ordinal>`): a procedure template's own sections, added whole, never merged across
 *   procedures, even when two procedures have similar wording (rule 1).
 * - **body** (`g.s<ordinal>`): the same kind of sections from the record's own general or GA template.
 * - **module** (`m.la.s<n>`, `m.rad.s<n>`): the general LA and radiography modules, once each (rule 3).
 * - **general**: sections with a `dedupe_key` or of type `general`. The first occurrence of a `dedupe_key` wins, in
 *   procedure order; text is never compared (rule 4).
 * - **closing**: patient_questions, patient_ack, doctor_ack, guardian, in that order, deduplicated the same way.
 *
 * Output order (rule 5): procedure blocks, body, LA module, radiography module, general, closing. Sections whose
 * condition is false are dropped (rule 2); guardian sections need `is_minor` whatever their condition. A GA record
 * holds only its GA template; a treatment record never holds a GA template (rule 6).
 *
 * Placeholders are filled from the procedure a block comes from; blocks of modules and of the record's own template
 * use the procedure's values when there is exactly one procedure. A placeholder without a value stays `{{name}}`.
 * The patient placeholders (`{{patient_name}}` …) stay as they are in the stored content: they are filled, masked,
 * only when the document is shown (PatientPlaceholders), so no patient value is copied into the revisions.
 */
final class Composer
{
    private const CLOSING_ORDER = [
        SectionType::PatientQuestions->value => 0,
        SectionType::PatientAck->value => 1,
        SectionType::DoctorAck->value => 2,
        SectionType::Guardian->value => 3,
    ];

    public function __construct(private readonly TemplateResolver $resolver) {}

    public function compose(CompositionInput $input): Composition
    {
        return match ($input->kind) {
            ConsentKind::Treatment => $this->treatment($input),
            ConsentKind::General => $this->generalRecord($input),
            default => $this->ga($input),
        };
    }

    private function treatment(CompositionInput $input): Composition
    {
        $versions = [];
        $specialtyId = null;
        foreach ($input->procedures as $i => $selection) {
            $versions[$i + 1] = $this->resolver->forProcedure($selection->procedureId, $i, $input->demo);
            $specialtyId ??= $this->resolver->procedure($selection->procedureId)?->specialty_id;
        }
        $modules = $this->modules($input);

        $buckets = new Buckets;
        foreach ($versions as $n => $resolved) {
            $placeholders = $input->procedures[$n - 1]->placeholders;
            foreach ($this->kept($resolved, $input) as $section) {
                $buckets->add($section, $this->block($resolved, $section, "p{$n}", 'procedure', $n, $placeholders));
            }
        }
        $this->addModules($buckets, $modules, $input);

        return new Composition($buckets->ordered(), self::watermark([...$versions, ...$modules]), $versions, null, $specialtyId);
    }

    private function generalRecord(CompositionInput $input): Composition
    {
        $main = $this->resolver->general((string) $input->generalTemplateId, $input->demo);
        $modules = $this->modules($input);
        $buckets = new Buckets;
        $this->addMain($buckets, $main, $input);
        $this->addModules($buckets, $modules, $input);

        return new Composition($buckets->ordered(), self::watermark([$main, ...$modules]), [], $main, $main->template->specialty_id);
    }

    /** Only the GA template: never a procedure's sections, never the LA or radiography module. */
    private function ga(CompositionInput $input): Composition
    {
        $specialties = [];
        foreach ($input->procedures as $selection) {
            $specialty = $this->resolver->procedure($selection->procedureId)?->specialty_id;
            if ($specialty !== null) {
                $specialties[] = $specialty;
            }
        }
        $main = $this->resolver->ga($specialties, $input->demo);
        $buckets = new Buckets;
        $this->addMain($buckets, $main, $input);

        return new Composition($buckets->ordered(), self::watermark([$main]), [], $main, $main->template->specialty_id ?? ($specialties[0] ?? null));
    }

    /**
     * A withdrawal or addendum record (docs/dental-consent-api.md §12.3): only its own template, as the body (`g.s<n>`),
     * with no procedure, no module and no GA content. Guardian sections follow `is_minor` as everywhere.
     */
    public function linked(TemplateKind $kind, bool $isMinor, bool $demo): Composition
    {
        $input = new CompositionInput(ConsentKind::General, [], false, false, $isMinor, $demo);
        $main = $this->resolver->linked($kind, $demo);
        $buckets = new Buckets;
        $this->addMain($buckets, $main, $input);

        return new Composition($buckets->ordered(), self::watermark([$main]), [], $main, $main->template->specialty_id);
    }

    /** @return list<array{0: string, 1: ResolvedVersion}> */
    private function modules(CompositionInput $input): array
    {
        $modules = [];
        if ($input->localAnaesthesia) {
            $modules[] = ['m.la', $this->resolver->module(TemplateResolver::MODULE_LA, $input->demo)];
        }
        if ($input->radiography) {
            $modules[] = ['m.rad', $this->resolver->module(TemplateResolver::MODULE_RADIOGRAPHY, $input->demo)];
        }

        return $modules;
    }

    /** @param list<array{0: string, 1: ResolvedVersion}> $modules */
    private function addModules(Buckets $buckets, array $modules, CompositionInput $input): void
    {
        $placeholders = self::sharedPlaceholders($input);
        foreach ($modules as [$prefix, $resolved]) {
            foreach ($this->kept($resolved, $input) as $section) {
                $buckets->addModule($this->block($resolved, $section, $prefix, 'module', null, $placeholders));
            }
        }
    }

    private function addMain(Buckets $buckets, ResolvedVersion $main, CompositionInput $input): void
    {
        $placeholders = self::sharedPlaceholders($input);
        foreach ($this->kept($main, $input) as $section) {
            $buckets->add($section, $this->block($main, $section, 'g', 'general', null, $placeholders), body: true);
        }
    }

    /** @return iterable<TemplateSection> The sections whose condition holds (rule 2), guardian only for a minor. */
    private function kept(ResolvedVersion $resolved, CompositionInput $input): iterable
    {
        foreach ($resolved->sections() as $section) {
            $keep = match ($section->condition) {
                SectionCondition::Always => true,
                SectionCondition::LocalAnaesthesia => $input->localAnaesthesia,
                SectionCondition::Radiography => $input->radiography,
                SectionCondition::Minor => $input->isMinor,
            };
            if ($section->section_type === SectionType::Guardian && ! $input->isMinor) {
                $keep = false;
            }
            if ($keep) {
                yield $section;
            }
        }
    }

    /**
     * @param  array<string, string|null>  $placeholders
     * @return array<string, mixed>
     */
    private function block(ResolvedVersion $resolved, TemplateSection $section, string $prefix, string $group, ?int $procedureIndex, array $placeholders): array
    {
        $closingOrGeneral = isset(self::CLOSING_ORDER[$section->section_type->value])
            || $section->dedupe_key !== null || $section->section_type === SectionType::General;

        return [
            'key' => "{$prefix}.s{$section->ordinal}",
            'group' => $group === 'procedure' && $closingOrGeneral ? 'general' : $group,
            'procedure_index' => $procedureIndex,
            'section_type' => $section->section_type->value,
            'condition' => $section->condition->value,
            'dedupe_key' => $section->dedupe_key,
            'edit_policy' => $section->edit_policy->value,
            'mandatory' => $section->mandatory,
            'review_on_change' => $section->review_on_change,
            'body_ar' => self::fill($section->body_ar, $placeholders),
            'body_en' => self::fill($section->body_en, $placeholders),
            'source' => ['template_id' => $resolved->template->id, 'version_id' => $resolved->version->id, 'section_id' => $section->id],
        ];
    }

    /** @param array<string, string|null> $placeholders */
    public static function fill(string $text, array $placeholders): string
    {
        return (string) preg_replace_callback('/\{\{\s*([^{}]*?)\s*\}\}/u', function (array $m) use ($placeholders): string {
            $value = $placeholders[$m[1]] ?? null;
            if (in_array($m[1], ContentRules::PROCEDURE_PLACEHOLDERS, true) && is_string($value) && trim($value) !== '') {
                return trim($value);
            }

            return '{{'.$m[1].'}}';
        }, $text);
    }

    /** @return array<string, string|null> */
    private static function sharedPlaceholders(CompositionInput $input): array
    {
        return count($input->procedures) === 1 ? $input->procedures[0]->placeholders : [];
    }

    /** @param array<int|string, ResolvedVersion|array{0: string, 1: ResolvedVersion}> $used */
    private static function watermark(array $used): ?string
    {
        foreach ($used as $item) {
            $resolved = is_array($item) ? $item[1] : $item;
            if ($resolved->isDraft()) {
                return Composition::WATERMARK_DRAFT;
            }
        }

        return null;
    }

    /** @internal Used by Buckets. */
    public static function closingRank(string $type): ?int
    {
        return self::CLOSING_ORDER[$type] ?? null;
    }
}
