<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\EditPolicy;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Library\SectionData;
use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\DentalSpecialty;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Models\TemplateVersion;
use App\Modules\Identity\Models\User;

/** Synthetic library rows for the template tests. The wording is placeholder text, not clinical content. */
trait LibraryFixtures
{
    private int $librarySeq = 0;

    protected function specialty(string $code = 'endodontics', bool $active = true): DentalSpecialty
    {
        return DentalSpecialty::query()->firstOrCreate(['code' => $code], [
            'name_ar' => 'تخصص تجريبي', 'name_en' => 'Test specialty', 'ordinal' => 10, 'active' => $active,
        ]);
    }

    protected function procedureOf(DentalSpecialty $specialty, ?string $code = null): Procedure
    {
        return Procedure::query()->create([
            'specialty_id' => $specialty->id, 'code' => $code ?? 'TEST-PROC-'.(++$this->librarySeq),
            'name_ar' => 'إجراء تجريبي', 'name_en' => 'Test procedure', 'local_anaesthesia_default' => true, 'radiography_default' => false,
        ]);
    }

    protected function sectionData(string $suffix = ''): SectionData
    {
        return new SectionData(
            SectionType::Description, SectionCondition::Always, null, EditPolicy::Locked, true, false,
            'نص تجريبي للسن {{tooth}}'.$suffix, 'Synthetic text for tooth {{tooth}}'.$suffix,
        );
    }

    /** A template with draft version 1 holding one section. */
    protected function draftTemplate(TemplateKind $kind = TemplateKind::Procedure, ?Procedure $procedure = null, ?string $code = null): ConsentTemplate
    {
        if ($kind === TemplateKind::Procedure) {
            $procedure ??= $this->procedureOf($this->specialty());
        }
        $template = app(TemplateLibrary::class)->create([
            'code' => $code ?? 'TEST-TPL-'.(++$this->librarySeq), 'kind' => $kind,
            'specialty_id' => $procedure?->specialty_id, 'procedure_id' => $procedure?->id,
            'title_ar' => 'نموذج تجريبي', 'title_en' => 'Test template', 'selectable' => $kind !== TemplateKind::Module,
        ]);
        app(TemplateLibrary::class)->replaceSections($this->version($template, 1), [$this->sectionData()]);

        return $template->refresh();
    }

    protected function publishedTemplate(TemplateKind $kind = TemplateKind::Procedure, ?Procedure $procedure = null): ConsentTemplate
    {
        $template = $this->draftTemplate($kind, $procedure);
        $this->publishVersion($this->version($template, 1));

        return $template->refresh();
    }

    protected function publishVersion(TemplateVersion $version): TemplateVersion
    {
        return app(TemplateLibrary::class)->publish($version, 'د. مراجع سريري (تجريبي)', 'أ. مراجع قانوني (تجريبي)', now()->toDateString(), $this->libraryAdmin());
    }

    protected function version(ConsentTemplate $template, int $no): TemplateVersion
    {
        return TemplateVersion::query()->where('template_id', $template->id)->where('version_no', $no)->firstOrFail();
    }

    private function libraryAdmin(): User
    {
        $admin = User::query()->where('email', 'library-admin@dentlegal.test')->first();
        if ($admin === null) {
            $admin = User::factory()->create(['phone_e164' => null, 'email' => 'library-admin@dentlegal.test']);
            $admin->assignRole('super_admin');
        }

        return $admin;
    }
}
