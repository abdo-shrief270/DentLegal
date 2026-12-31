<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Support\TokenAbility;
use App\Modules\Identity\Models\User;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** docs/dental-consent-api.md §5: what the app sees of the library. Read routes need no entitlement. */
class TemplateLibraryReadTest extends TestCase
{
    use ConsentFixtures;
    use LibraryFixtures;

    private User $doctor;

    protected function setUp(): void
    {
        parent::setUp();
        $this->doctor = $this->actingAsDentist();
    }

    private function demoClinic(): Clinic
    {
        $clinic = $this->clinic($this->doctor);
        $clinic->update(['is_demo' => true]);

        return $clinic;
    }

    /** @return list<string> */
    private function listedCodes(array $headers = [], string $query = ''): array
    {
        return collect($this->getJson('/api/v1/dc/templates'.$query, $headers)->assertOk()->json('data'))->pluck('code')->all();
    }

    public function test_only_selectable_active_templates_with_a_published_version_are_listed(): void
    {
        $published = $this->publishedTemplate();
        $draft = $this->draftTemplate();
        $module = $this->publishedTemplate(TemplateKind::Module);
        $retired = $this->publishedTemplate();
        app(TemplateLibrary::class)->retire($retired);
        $hidden = $this->publishedTemplate();
        $hidden->update(['selectable' => false]);

        $this->assertSame([$published->code], $this->listedCodes());
        $this->getJson('/api/v1/dc/templates')->assertJsonPath('data.0.is_draft', false)
            ->assertJsonPath('data.0.current_version_no', 1)->assertJsonPath('meta.next_cursor', null)
            // The same meta as the patient search (Laravel's cursor meta).
            ->assertJsonPath('meta.prev_cursor', null)->assertJsonPath('meta.per_page', 50)
            ->assertJsonPath('meta.path', url('/api/v1/dc/templates'));

        $this->getJson("/api/v1/dc/templates/{$published->id}")->assertOk()
            ->assertJsonPath('data.code', $published->code)->assertJsonPath('data.version.status', 'published')
            ->assertJsonPath('data.version.sections.0.section_type', 'description')
            ->assertJsonPath('data.version.sections.0.body_en', 'Synthetic text for tooth {{tooth}}');
        $this->getJson("/api/v1/dc/templates/{$draft->id}")->assertStatus(409)->assertJsonPath('error.code', 'template_not_published');
        foreach ([$module, $retired, $hidden] as $never) {
            $this->getJson("/api/v1/dc/templates/{$never->id}")->assertNotFound();
            $this->getJson("/api/v1/dc/templates/{$never->id}/versions")->assertNotFound();
        }
    }

    public function test_a_demo_clinic_also_sees_drafts_flagged_and_prefers_the_published_version(): void
    {
        $clinic = $this->demoClinic();
        $headers = ['X-Clinic-Id' => $clinic->id];
        $published = $this->publishedTemplate();
        app(TemplateLibrary::class)->newVersion($published); // draft v2 next to published v1
        $draft = $this->draftTemplate();
        $module = $this->draftTemplate(TemplateKind::Module);

        $rows = collect($this->getJson('/api/v1/dc/templates', $headers)->assertOk()->json('data'))->keyBy('code');
        $this->assertEqualsCanonicalizing([$published->code, $draft->code], $rows->keys()->all());
        $this->assertFalse($rows[$published->code]['is_draft']);
        $this->assertSame(1, $rows[$published->code]['current_version_no']);
        $this->assertTrue($rows[$draft->code]['is_draft']);
        $this->assertNotContains($module->code, $rows->keys()->all());

        $this->getJson("/api/v1/dc/templates/{$draft->id}", $headers)->assertOk()
            ->assertJsonPath('data.is_draft', true)->assertJsonPath('data.version.status', 'draft');
        $this->assertSame(['draft', 'published'], collect($this->getJson("/api/v1/dc/templates/{$published->id}/versions", $headers)->json('data'))->pluck('status')->all());
        $this->getJson("/api/v1/dc/templates/{$module->id}", $headers)->assertNotFound();

        // The same doctor in a normal clinic sees no drafts.
        $normal = $this->clinic($this->doctor);
        $this->assertSame([$published->code], $this->listedCodes(['X-Clinic-Id' => $normal->id]));
        $this->assertSame(['published'], collect($this->getJson("/api/v1/dc/templates/{$published->id}/versions", ['X-Clinic-Id' => $normal->id])->json('data'))->pluck('status')->all());
    }

    public function test_versions_list_archived_and_published_versions_after_a_republish(): void
    {
        $template = $this->publishedTemplate();
        $v2 = app(TemplateLibrary::class)->newVersion($template);
        $this->publishVersion($v2);

        $this->getJson("/api/v1/dc/templates/{$template->id}/versions")->assertOk()
            ->assertJsonPath('data.0.version_no', 2)->assertJsonPath('data.0.status', 'published')
            ->assertJsonPath('data.1.version_no', 1)->assertJsonPath('data.1.status', 'archived');
        $this->getJson("/api/v1/dc/templates/{$template->id}")->assertJsonPath('data.current_version_no', 2);
    }

    public function test_filters_and_search(): void
    {
        $endo = $this->publishedTemplate();
        $endo->update(['title_en' => 'Root canal treatment']);
        $ga = $this->publishedTemplate(TemplateKind::Ga);

        $this->assertSame([$ga->code], $this->listedCodes([], '?kind=ga'));
        $this->assertSame([$endo->code], $this->listedCodes([], '?q=canal'));
        $this->assertSame([$endo->code], $this->listedCodes([], '?specialty_id='.$endo->specialty_id));
        $this->assertSame([], $this->listedCodes([], '?q=%25'));
        $this->getJson('/api/v1/dc/templates?kind=module')->assertUnprocessable();
    }

    public function test_specialties_and_procedures_with_their_template(): void
    {
        $specialty = $this->specialty('endodontics');
        $this->specialty('retired_specialty', false);
        $withTemplate = $this->procedureOf($specialty, 'ENDO-A');
        $draftOnly = $this->procedureOf($specialty, 'ENDO-B');
        $template = $this->publishedTemplate(TemplateKind::Procedure, $withTemplate);
        $this->draftTemplate(TemplateKind::Procedure, $draftOnly);

        $this->getJson('/api/v1/dc/specialties')->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.code', 'endodontics')->assertJsonStructure(['data' => [['id', 'code', 'name_ar', 'name_en', 'ordinal']]]);

        $rows = collect($this->getJson('/api/v1/dc/procedures?specialty_id='.$specialty->id)->assertOk()->json('data'))->keyBy('code');
        $this->assertSame($template->id, $rows['ENDO-A']['template_id']);
        $this->assertTrue($rows['ENDO-A']['local_anaesthesia_default']);
        $this->assertNull($rows['ENDO-B']['template_id']);

        $demo = $this->demoClinic();
        $rows = collect($this->getJson('/api/v1/dc/procedures', ['X-Clinic-Id' => $demo->id])->json('data'))->keyBy('code');
        $this->assertNotNull($rows['ENDO-B']['template_id']);
    }

    public function test_employees_read_the_library_and_no_entitlement_is_needed(): void
    {
        $template = $this->publishedTemplate();
        $clinic = $this->clinic($this->doctor);
        $staff = User::factory()->clinicStaff()->create();
        $this->member($clinic, $staff, MembershipRole::Staff);
        $this->grant($clinic, $staff, $this->doctor);
        Sanctum::actingAs($staff, [TokenAbility::CLINIC_STAFF]);

        $this->getJson('/api/v1/dc/templates', ['X-Clinic-Id' => $clinic->id, 'X-Doctor-Id' => $this->doctor->id])
            ->assertOk()->assertJsonPath('data.0.id', $template->id);
        $this->getJson('/api/v1/dc/templates')->assertForbidden(); // employees always name the clinic and doctor

        // A disabled doctor is not entitled to create, but still reads the library.
        $this->doctor->update(['status' => 'disabled']);
        $this->actingAsDentist($this->doctor);
        $this->getJson('/api/v1/dc/specialties')->assertOk();
    }

    public function test_the_library_needs_a_consent_token(): void
    {
        $this->app['auth']->forgetGuards();
        $lawyer = User::factory()->lawyer()->create();
        Sanctum::actingAs($lawyer, ['*']);
        $this->getJson('/api/v1/dc/templates')->assertForbidden();
    }
}
