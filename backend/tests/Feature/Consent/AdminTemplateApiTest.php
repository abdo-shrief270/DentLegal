<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Library\SectionData;
use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\TemplateSection;
use App\Modules\Consent\Models\TemplateVersion;
use App\Modules\Consent\Support\TokenAbility;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use Illuminate\Database\QueryException;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** docs/dental-consent-api.md §6: template administration under /api/v1/admin/dc, role admin only. */
class AdminTemplateApiTest extends TestCase
{
    use LibraryFixtures;

    private const BASE = '/api/v1/admin/dc';

    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/']);
        $this->admin = User::factory()->create(['phone_e164' => null, 'email' => 'dc-admin@dentlegal.test', 'password' => 'password-123']);
        $this->admin->assignRole('super_admin');
        $this->signIn($this->admin);
    }

    private function signIn(User $user): void
    {
        $user->refresh();
        $user->forceFill(['two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()])->save();
        $this->app['auth']->forgetGuards();
        $this->flushSession();
        $this->actingAs($user, 'web')->withSession([DashboardAuthController::PASSED => time()]);
    }

    /** @return array<string, mixed> */
    private function section(array $overrides = []): array
    {
        return [
            'section_type' => 'risks', 'condition' => 'always', 'dedupe_key' => null, 'edit_policy' => 'deletion_restricted',
            'mandatory' => true, 'review_on_change' => false,
            'body_ar' => "قد يحدث ألم مؤقت حول السن {{tooth}}.\n\n- تورم بسيط.", 'body_en' => "Temporary pain may occur around tooth {{tooth}}.\n\n- Mild swelling.",
            ...$overrides,
        ];
    }

    /** @return array<string, string> */
    private function reviewers(): array
    {
        return ['clinical_reviewer' => 'د. مراجع سريري (تجريبي)', 'legal_reviewer' => 'أ. مراجع قانوني (تجريبي)', 'approved_on' => now()->toDateString()];
    }

    /** @return list<array{0: string, 1: string}> */
    private function routes(string $templateId, string $versionId, string $specialtyId, string $procedureId): array
    {
        return [
            ['GET', '/specialties'], ['POST', '/specialties'], ['PATCH', "/specialties/{$specialtyId}"],
            ['GET', '/procedures'], ['POST', '/procedures'], ['PATCH', "/procedures/{$procedureId}"],
            ['GET', '/templates'], ['POST', '/templates'], ['GET', "/templates/{$templateId}"], ['PATCH', "/templates/{$templateId}"],
            ['POST', "/templates/{$templateId}/retire"], ['POST', "/templates/{$templateId}/versions"],
            ['GET', "/versions/{$versionId}"], ['PUT', "/versions/{$versionId}/sections"], ['POST', "/versions/{$versionId}/publish"],
            ['POST', '/import'],
        ];
    }

    public function test_every_route_is_for_admins_only(): void
    {
        $template = $this->draftTemplate();
        $version = $this->version($template, 1);
        $procedure = $template->procedure()->firstOrFail();
        $routes = $this->routes($template->id, $version->id, $procedure->specialty_id, $procedure->id);

        $dentist = User::factory()->dentist()->create();
        $staff = User::factory()->clinicStaff()->create();
        $lawyer = User::factory()->lawyer()->create();
        foreach ([[$dentist, ['dentist']], [$staff, [TokenAbility::CLINIC_STAFF]]] as [$user, $abilities]) {
            $this->app['auth']->forgetGuards();
            $this->flushSession();
            Sanctum::actingAs($user, $abilities);
            foreach ($routes as [$method, $path]) {
                $this->json($method, self::BASE.$path)->assertForbidden();
            }
        }
        // A lawyer signed in to the portal with two-factor still isn't an admin.
        $this->signIn($lawyer);
        foreach ($routes as [$method, $path]) {
            $this->json($method, self::BASE.$path)->assertForbidden();
        }
        // An admin without the two-factor step of this session is refused too.
        $this->app['auth']->forgetGuards();
        $this->flushSession();
        $this->actingAs($this->admin->refresh(), 'web');
        $this->getJson(self::BASE.'/templates')->assertForbidden()->assertJsonPath('error.code', 'two_factor_required');

        $this->assertSame(1, TemplateVersion::query()->count(), 'nothing was created by a refused call');
    }

    public function test_specialties_and_procedures_crud(): void
    {
        $id = $this->postJson(self::BASE.'/specialties', ['code' => 'test_specialty', 'name_ar' => 'تخصص تجريبي', 'name_en' => 'Test specialty', 'ordinal' => 5, 'active' => true])
            ->assertCreated()->assertJsonPath('data.code', 'test_specialty')->json('data.id');
        $this->postJson(self::BASE.'/specialties', ['code' => 'test_specialty', 'name_ar' => 'مكرر', 'name_en' => 'Duplicate'])->assertUnprocessable();
        $this->patchJson(self::BASE."/specialties/{$id}", ['active' => false, 'name_en' => 'Renamed'])->assertOk()
            ->assertJsonPath('data.active', false)->assertJsonPath('data.name_en', 'Renamed')->assertJsonPath('data.code', 'test_specialty');
        $this->getJson(self::BASE.'/specialties')->assertOk()->assertJsonPath('data.0.id', $id);

        $procedureId = $this->postJson(self::BASE.'/procedures', [
            'specialty_id' => $id, 'code' => 'TEST-PROC', 'name_ar' => 'إجراء تجريبي', 'name_en' => 'Test procedure',
            'local_anaesthesia_default' => true, 'radiography_default' => false, 'active' => true,
        ])->assertCreated()->assertJsonPath('data.local_anaesthesia_default', true)->json('data.id');
        $this->patchJson(self::BASE."/procedures/{$procedureId}", ['radiography_default' => true])->assertOk()->assertJsonPath('data.radiography_default', true);
        $this->getJson(self::BASE.'/procedures?specialty_id='.$id)->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.code', 'TEST-PROC');
        $this->postJson(self::BASE.'/procedures', ['specialty_id' => $id, 'code' => 'lower-case', 'name_ar' => 'إجراء', 'name_en' => 'Procedure'])
            ->assertUnprocessable()->assertJsonValidationErrors('code');

        // Radiology holds modules only.
        $radiology = $this->specialty('radiology');
        $this->postJson(self::BASE.'/procedures', ['specialty_id' => $radiology->id, 'code' => 'RAD-X', 'name_ar' => 'إجراء', 'name_en' => 'Procedure'])
            ->assertUnprocessable()->assertJsonValidationErrors('specialty_id')
            ->assertJsonPath('error.details.fields.specialty_id.0', 'تخصص الأشعة يضم الوحدات فقط.')
            ->assertJsonPath('error.details.codes.specialty_id', ['modules_only_specialty']);
    }

    public function test_the_procedure_list_is_ordered_by_specialty_ordinal_then_name(): void
    {
        $late = $this->postJson(self::BASE.'/specialties', ['code' => 'late', 'name_ar' => 'تخصص ب', 'name_en' => 'Late', 'ordinal' => 9])->json('data.id');
        $early = $this->postJson(self::BASE.'/specialties', ['code' => 'early', 'name_ar' => 'تخصص أ', 'name_en' => 'Early', 'ordinal' => 1])->json('data.id');
        foreach ([[$late, 'A-1', 'أ'], [$early, 'Z-2', 'ب'], [$early, 'Z-1', 'ت'], [$early, 'A-9', 'ج']] as [$specialty, $code, $name]) {
            $this->postJson(self::BASE.'/procedures', ['specialty_id' => $specialty, 'code' => $code, 'name_ar' => "إجراء {$name}", 'name_en' => "Procedure {$code}"])->assertCreated();
        }

        $this->assertSame(['Z-2', 'Z-1', 'A-9', 'A-1'], array_column($this->getJson(self::BASE.'/procedures')->assertOk()->json('data'), 'code'));
    }

    public function test_create_a_template_with_draft_version_one_then_update_and_list(): void
    {
        $procedure = $this->procedureOf($this->specialty());
        $res = $this->postJson(self::BASE.'/templates', [
            'code' => 'TEST-RCT', 'kind' => 'procedure', 'procedure_id' => $procedure->id,
            'title_ar' => 'نموذج تجريبي', 'title_en' => 'Test template', 'selectable' => true,
        ])->assertCreated()
            ->assertJsonPath('data.specialty_id', $procedure->specialty_id)->assertJsonPath('data.status', 'active')
            ->assertJsonPath('data.current_version_id', null)
            ->assertJsonPath('data.versions.0.version_no', 1)->assertJsonPath('data.versions.0.status', 'draft');
        $id = $res->json('data.id');

        $this->patchJson(self::BASE."/templates/{$id}", ['title_en' => 'Renamed template', 'selectable' => false])->assertOk()
            ->assertJsonPath('data.title_en', 'Renamed template')->assertJsonPath('data.selectable', false);
        $draftId = $res->json('data.versions.0.id');
        $this->getJson(self::BASE."/templates/{$id}")->assertOk()->assertJsonCount(1, 'data.versions')
            ->assertJsonPath('data.has_draft', true)->assertJsonPath('data.draft_version_id', $draftId);
        $this->getJson(self::BASE.'/templates?kind=procedure&status=active&q=renamed')->assertOk()
            ->assertJsonPath('data.0.id', $id)->assertJsonPath('data.0.latest_version.status', 'draft')->assertJsonPath('meta.next_cursor', null)
            ->assertJsonPath('data.0.has_draft', true)->assertJsonPath('data.0.draft_version_id', $draftId);
        $this->getJson(self::BASE.'/templates?status=retired')->assertOk()->assertJsonCount(0, 'data');
    }

    public function test_template_rules_are_clean_validation_errors(): void
    {
        $procedure = $this->procedureOf($this->specialty());
        $base = ['title_ar' => 'نموذج تجريبي', 'title_en' => 'Test template'];

        $this->postJson(self::BASE.'/templates', [...$base, 'code' => 'MOD-X', 'kind' => 'module', 'selectable' => true])
            ->assertUnprocessable()->assertJsonPath('error.code', 'validation_failed')->assertJsonValidationErrors('selectable');
        $this->postJson(self::BASE.'/templates', [...$base, 'code' => 'PED-GA', 'kind' => 'general'])->assertUnprocessable()->assertJsonValidationErrors('kind');
        $this->postJson(self::BASE.'/templates', ['code' => 'LA-X', 'kind' => 'general', 'title_ar' => 'إقرار التخدير الموضعي', 'title_en' => 'Local anaesthesia consent'])
            ->assertUnprocessable()->assertJsonValidationErrors('kind');
        $this->postJson(self::BASE.'/templates', [...$base, 'code' => 'PROC-X', 'kind' => 'procedure'])->assertUnprocessable()->assertJsonValidationErrors('procedure_id');
        $this->postJson(self::BASE.'/templates', [...$base, 'code' => 'GEN-X', 'kind' => 'general', 'procedure_id' => $procedure->id])->assertUnprocessable()->assertJsonValidationErrors('procedure_id');

        // A module created without `selectable` is not selectable; turning it on later is refused.
        $module = $this->postJson(self::BASE.'/templates', [...$base, 'code' => 'MOD-OK', 'kind' => 'module'])->assertCreated()->assertJsonPath('data.selectable', false)->json('data.id');
        $this->patchJson(self::BASE."/templates/{$module}", ['selectable' => true])->assertUnprocessable()->assertJsonValidationErrors('selectable');
        $this->assertFalse(ConsentTemplate::query()->findOrFail($module)->selectable);
        $this->assertSame(0, ConsentTemplate::query()->where('code', 'MOD-X')->count());

        // §12.3: withdrawal and addendum templates are picked by the server, never selectable.
        foreach (['withdrawal', 'addendum'] as $kind) {
            $code = 'TEST-'.strtoupper($kind);
            $this->postJson(self::BASE.'/templates', [...$base, 'code' => $code.'-X', 'kind' => $kind, 'selectable' => true])
                ->assertUnprocessable()->assertJsonPath('error.details.codes.selectable', ['kind_not_selectable']);
            $id = $this->postJson(self::BASE.'/templates', [...$base, 'code' => $code, 'kind' => $kind])->assertCreated()
                ->assertJsonPath('data.kind', $kind)->assertJsonPath('data.selectable', false)->json('data.id');
            $this->patchJson(self::BASE."/templates/{$id}", ['selectable' => true])->assertUnprocessable()->assertJsonPath('error.details.codes.selectable', ['kind_not_selectable']);
        }
    }

    public function test_replace_sections_of_a_draft_with_content_checks(): void
    {
        $template = $this->draftTemplate();
        $version = $this->version($template, 1);

        $this->putJson(self::BASE."/versions/{$version->id}/sections", ['layout' => 'sequential', 'sections' => [
            $this->section(['section_type' => 'description']),
            $this->section(),
            $this->section(['section_type' => 'local_anaesthesia', 'condition' => 'local_anaesthesia', 'body_ar' => 'ملاحظة تخدير موضعي خاصة بالإجراء.', 'body_en' => 'A procedure-specific local anaesthesia note.']),
        ]])->assertOk()
            ->assertJsonPath('data.layout', 'sequential')->assertJsonCount(3, 'data.sections')
            ->assertJsonPath('data.sections.2.ordinal', 3)->assertJsonPath('data.sections.2.condition', 'local_anaesthesia')
            ->assertJsonPath('meta.warnings', []);

        $bad = fn (array $section) => $this->putJson(self::BASE."/versions/{$version->id}/sections", ['sections' => [$this->section(), $section]]);
        $bad($this->section(['body_en' => 'Pain occurs in about 5% of cases.']))->assertUnprocessable()->assertJsonValidationErrors('sections.1.body_en')
            ->assertJsonPath('error.details.fields', ['sections.1.body_en' => ['النسب المئوية غير مسموحة: صِف المخاطر وصفًا نوعيًا. (السطر 1)']])
            ->assertJsonPath('error.details.codes', ['sections.1.body_en' => ['percentage_not_allowed']]);
        $bad($this->section(['body_ar' => 'يحدث الألم في ٥ ٪ من الحالات.']))->assertUnprocessable()->assertJsonValidationErrors('sections.1.body_ar');
        $bad($this->section(['body_en' => 'Nerve injury happens in 1 in 1000 cases.']))->assertUnprocessable()->assertJsonValidationErrors('sections.1.body_en');
        $bad($this->section(['body_en' => 'Fill in {{patient_birthdate}}.']))->assertUnprocessable()->assertJsonValidationErrors('sections.1.body_en');
        $bad($this->section(['body_ar' => 'Only English here.']))->assertUnprocessable()->assertJsonValidationErrors('sections.1.body_ar');
        $bad($this->section(['body_en' => '']))->assertUnprocessable()->assertJsonValidationErrors('sections.1.body_en');
        $bad($this->section(['section_type' => 'local_anaesthesia', 'condition' => 'always']))->assertUnprocessable()->assertJsonValidationErrors('sections.1.condition');
        $bad($this->section(['section_type' => 'radiography']))->assertUnprocessable()->assertJsonValidationErrors('sections.1.condition')
            ->assertJsonPath('error.details.codes', ['sections.1.condition' => ['condition_required']]);

        $this->assertSame(3, TemplateSection::query()->where('version_id', $version->id)->count(), 'a refused list changes nothing');

        // Unconditional LA wording is accepted with a warning.
        $this->putJson(self::BASE."/versions/{$version->id}/sections", ['sections' => [
            $this->section(['body_en' => 'Local anaesthesia is given first.', 'body_ar' => 'يُعطى التخدير الموضعي أولًا.']),
        ]])->assertOk()->assertJsonCount(1, 'meta.warnings');
    }

    public function test_publish_needs_both_reviewers_and_the_date_then_freezes_and_archives(): void
    {
        $template = $this->draftTemplate();
        $v1 = $this->version($template, 1);

        foreach (['clinical_reviewer', 'legal_reviewer', 'approved_on'] as $missing) {
            $this->postJson(self::BASE."/versions/{$v1->id}/publish", [...$this->reviewers(), $missing => '  '])
                ->assertUnprocessable()->assertJsonPath('error.code', 'publish_requires_reviewers')->assertJsonPath('error.details.missing', [$missing]);
        }
        $this->postJson(self::BASE."/versions/{$v1->id}/publish", [...$this->reviewers(), 'approved_on' => now()->addDays(3)->toDateString()])
            ->assertUnprocessable()->assertJsonValidationErrors('approved_on');
        $this->assertSame('draft', $v1->refresh()->status->value);

        $sections = TemplateSection::query()->where('version_id', $v1->id)->orderBy('ordinal')->get();
        $expectedHash = TemplateLibrary::contentHash($sections->map(fn (TemplateSection $s) => SectionData::fromModel($s))->values()->all());
        $this->postJson(self::BASE."/versions/{$v1->id}/publish", $this->reviewers())->assertOk()
            ->assertJsonPath('data.status', 'published')->assertJsonPath('data.content_hash', $expectedHash)
            ->assertJsonPath('data.published_by', $this->admin->id)->assertJsonPath('data.approved_on', now()->toDateString());
        $this->assertSame($v1->id, $template->refresh()->current_version_id);
        // Published with no draft left: the portal reads it from the flags; is_draft keeps the app's meaning.
        $this->getJson(self::BASE."/templates/{$template->id}")->assertOk()
            ->assertJsonPath('data.has_draft', false)->assertJsonPath('data.draft_version_id', null)->assertJsonPath('data.is_draft', false);

        // A published version is frozen: clean 409s, not database errors.
        $this->putJson(self::BASE."/versions/{$v1->id}/sections", ['sections' => [$this->section()]])->assertStatus(409)->assertJsonPath('error.code', 'version_not_draft');
        $this->postJson(self::BASE."/versions/{$v1->id}/publish", $this->reviewers())->assertStatus(409)->assertJsonPath('error.code', 'version_not_draft');

        // A new version is a draft copy of the latest; only one draft at a time.
        $v2 = $this->postJson(self::BASE."/templates/{$template->id}/versions")->assertCreated()
            ->assertJsonPath('data.version_no', 2)->assertJsonPath('data.status', 'draft')
            ->assertJsonPath('data.sections.0.body_en', $sections[0]->body_en)->json('data.id');
        $this->postJson(self::BASE."/templates/{$template->id}/versions")->assertStatus(409)->assertJsonPath('error.code', 'version_draft_exists');
        $this->getJson(self::BASE."/templates/{$template->id}")->assertJsonPath('data.has_draft', true)->assertJsonPath('data.draft_version_id', $v2)
            ->assertJsonPath('data.current_version_no', 1);
        $this->putJson(self::BASE."/versions/{$v2}/sections", ['sections' => [$this->section()]])->assertOk();
        $this->postJson(self::BASE."/versions/{$v2}/publish", $this->reviewers())->assertOk()->assertJsonPath('data.status', 'published');

        $this->assertSame('archived', $v1->refresh()->status->value);
        $this->assertSame($expectedHash, $v1->content_hash, 'archiving keeps the version as it was');
        $this->assertSame($v2, $template->refresh()->current_version_id);
        $this->assertSame(1, TemplateVersion::query()->where('template_id', $template->id)->where('status', 'published')->count());
        $this->getJson(self::BASE."/versions/{$v1->id}")->assertOk()->assertJsonPath('data.status', 'archived')->assertJsonCount(1, 'data.sections');
        $this->getJson(self::BASE."/templates/{$template->id}")->assertOk()
            ->assertJsonPath('data.versions.0.status', 'published')->assertJsonPath('data.versions.1.status', 'archived');

        // The database itself still refuses a change to a frozen version.
        $this->expectException(QueryException::class);
        DB::table('template_sections')->where('version_id', $v2)->update(['body_en' => 'Changed']);
    }

    public function test_an_empty_draft_or_a_retired_template_is_not_published(): void
    {
        $template = $this->draftTemplate();
        $version = $this->version($template, 1);
        $this->putJson(self::BASE."/versions/{$version->id}/sections", ['sections' => []])->assertOk();
        $this->postJson(self::BASE."/versions/{$version->id}/publish", $this->reviewers())->assertUnprocessable()->assertJsonPath('error.code', 'version_empty');

        $this->putJson(self::BASE."/versions/{$version->id}/sections", ['sections' => [$this->section()]])->assertOk();
        $this->postJson(self::BASE."/templates/{$template->id}/retire")->assertOk()->assertJsonPath('data.status', 'retired');
        $this->postJson(self::BASE."/versions/{$version->id}/publish", $this->reviewers())->assertStatus(409)->assertJsonPath('error.code', 'template_retired');
        $this->postJson(self::BASE."/templates/{$template->id}/versions")->assertStatus(409)->assertJsonPath('error.code', 'template_retired');
    }

    public function test_retire_keeps_the_versions(): void
    {
        $template = $this->publishedTemplate();
        $this->postJson(self::BASE."/templates/{$template->id}/retire")->assertOk()->assertJsonPath('data.status', 'retired')
            ->assertJsonPath('data.current_version_id', $template->current_version_id);
        $this->assertSame('published', $this->version($template, 1)->status->value);
        $this->getJson(self::BASE.'/templates?status=retired')->assertOk()->assertJsonPath('data.0.id', $template->id);
        // The app side (hidden once retired) is covered by TemplateLibraryReadTest.
    }

    public function test_import_by_text_and_by_file_with_dry_run_and_line_numbered_errors(): void
    {
        $procedure = $this->procedureOf($this->specialty('endodontics'), 'ENDO-RCT');
        $text = <<<'TXT'
            @template
            code: IMPORT-RCT
            kind: procedure
            specialty: endodontics
            procedure: ENDO-RCT
            title_ar: نموذج مستورد تجريبي
            title_en: Imported test template

            @section
            type: description
            [ar]
            نص تجريبي للسن {{tooth}}.
            [en]
            Synthetic text for tooth {{tooth}}.
            TXT;

        $this->postJson(self::BASE.'/import?dry_run=1', ['text' => $text])->assertOk()
            ->assertJsonPath('data.dry_run', true)->assertJsonPath('data.template_id', null)->assertJsonPath('data.version_id', null);
        $this->assertSame(0, ConsentTemplate::query()->where('code', 'IMPORT-RCT')->count());

        $this->postJson(self::BASE.'/import?dry_run=1', ['text' => $text])->assertJsonPath('data.created', false);
        $res = $this->postJson(self::BASE.'/import', ['text' => $text])->assertCreated()->assertJsonPath('data.warnings', [])->assertJsonPath('data.created', true);
        $template = ConsentTemplate::query()->where('code', 'IMPORT-RCT')->firstOrFail();
        $this->assertSame($procedure->id, $template->procedure_id);
        $res->assertJsonPath('data.template_id', $template->id)->assertJsonPath('data.version_id', $this->version($template, 1)->id);

        $file = UploadedFile::fake()->createWithContent('import-rct.txt', str_replace('Synthetic text', 'Revised synthetic text', $text));
        $this->post(self::BASE.'/import', ['file' => $file])->assertOk()->assertJsonPath('data.version_id', $this->version($template, 1)->id)
            ->assertJsonPath('data.created', false);
        $this->assertStringStartsWith('Revised', TemplateSection::query()->where('version_id', $this->version($template, 1)->id)->value('body_en'));

        $broken = str_replace(['kind: procedure', 'Synthetic text'], ['kind: surgery', '1 in 1000 cases. Synthetic text'], $text);
        $this->postJson(self::BASE.'/import', ['text' => $broken])->assertUnprocessable()
            ->assertJsonPath('error.code', 'template_import_invalid')
            ->assertJsonPath('error.details.errors.0.line', 3)
            ->assertJsonPath('error.details.errors.1.line', 14)
            ->assertJsonPath('error.details.errors.1.message', 'معدلات المخاطر الرقمية (مثل «1 من كل 1000») غير مسموحة: صِف المخاطر وصفًا نوعيًا.');
        $this->postJson(self::BASE.'/import', [])->assertUnprocessable()->assertJsonPath('error.code', 'validation_failed');
    }
}
