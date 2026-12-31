<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Composition\TemplateResolver;
use App\Modules\Consent\Enums\EditPolicy;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Library\SectionData;
use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\DentalSpecialty;
use App\Modules\Consent\Models\Procedure;

/**
 * Library templates with chosen sections, for the composer and consent tests. Built through TemplateLibrary like
 * the portal does. All wording is synthetic placeholder text.
 */
trait CompositionFixtures
{
    use LibraryFixtures;

    /**
     * A section: [type, condition?, dedupe_key?, text?]. The text defaults to a unique marker so blocks can be traced.
     *
     * @param  array{0: SectionType, 1?: SectionCondition, 2?: string|null, 3?: string}  $s
     */
    protected function sec(array $s, string $marker): SectionData
    {
        $text = $s[3] ?? $marker;

        return new SectionData($s[0], $s[1] ?? SectionCondition::Always, $s[2] ?? null, EditPolicy::Locked, true, false, "نص {$text}", "Text {$text}");
    }

    /**
     * @param  list<array{0: SectionType, 1?: SectionCondition, 2?: string|null, 3?: string}>  $sections
     */
    protected function templateWith(TemplateKind $kind, array $sections, bool $publish = true, ?Procedure $procedure = null, ?string $code = null, ?DentalSpecialty $specialty = null): ConsentTemplate
    {
        $library = app(TemplateLibrary::class);
        $code ??= 'TEST-TPL-'.(++$this->librarySeq);
        $template = $library->create([
            'code' => $code, 'kind' => $kind,
            'specialty_id' => $procedure->specialty_id ?? $specialty?->id, 'procedure_id' => $procedure?->id,
            'title_ar' => 'نموذج '.$code, 'title_en' => 'Template '.$code, 'selectable' => $kind !== TemplateKind::Module,
        ]);
        $data = [];
        foreach ($sections as $i => $s) {
            $data[] = $this->sec($s, $code.'#'.($i + 1));
        }
        $library->replaceSections($this->version($template, 1), $data);
        if ($publish) {
            $this->publishVersion($this->version($template, 1));
        }

        return $template->refresh();
    }

    /**
     * A procedure with its own template.
     *
     * @param  list<array{0: SectionType, 1?: SectionCondition, 2?: string|null, 3?: string}>|null  $sections
     */
    protected function procedureWithTemplate(?array $sections = null, bool $publish = true, string $specialty = 'endodontics'): Procedure
    {
        $procedure = $this->procedureOf($this->specialty($specialty));
        $this->templateWith(TemplateKind::Procedure, $sections ?? [
            [SectionType::Description, SectionCondition::Always, null, 'وصف السن {{tooth}}'],
            [SectionType::Risks],
        ], $publish, $procedure);

        return $procedure;
    }

    /** The general LA and radiography modules, two sections each. */
    protected function modules(bool $publish = true): void
    {
        $this->templateWith(TemplateKind::Module, [
            [SectionType::LocalAnaesthesia, SectionCondition::LocalAnaesthesia, 'module.la.general'],
            [SectionType::LocalAnaesthesia, SectionCondition::LocalAnaesthesia, 'module.la.effects'],
        ], $publish, null, TemplateResolver::MODULE_LA);
        $this->templateWith(TemplateKind::Module, [
            [SectionType::Radiography, SectionCondition::Radiography, 'module.rad.general'],
            [SectionType::Radiography, SectionCondition::Radiography, 'module.rad.safety'],
        ], $publish, null, TemplateResolver::MODULE_RADIOGRAPHY);
    }
}
