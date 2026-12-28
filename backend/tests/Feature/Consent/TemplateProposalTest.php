<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\TemplateChangeProposal;
use App\Modules\Consent\Models\TemplateVersion;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** docs/dental-consent-api.md §10: proposals from a customised consent, and the admin queue that decides them. */
class TemplateProposalTest extends TestCase
{
    use CustomizationFixtures;

    private const ADMIN = '/api/v1/admin/dc/proposals';

    protected function setUp(): void
    {
        parent::setUp();
        $this->setUpCustomizationWorld();
    }

    private function submit(array $keys, ?string $note = 'اقتراح تجريبي', ?string $consentId = null): TestResponse
    {
        return $this->postJson('/api/v1/dc/consents/'.($consentId ?? $this->consentId).'/customizations/submit-for-review', ['block_keys' => $keys, 'note' => $note], $this->headers());
    }

    /** p1.s1 rewritten in English (with the tooth number), p1.s3 appended in Arabic, an addition x1. */
    private function customiseAndSubmit(): string
    {
        $this->customise([
            ['op' => 'replace', 'key' => 'p1.s1', 'lang' => 'en', 'text' => 'Tooth 36 will be treated over two visits.'],
            ['op' => 'append', 'key' => 'p1.s3', 'lang' => 'ar', 'text' => 'ويخفف الألم.'],
            ['op' => 'add_block', 'after_key' => 'p1.s5', 'body_ar' => 'ملاحظة.'],
        ])->assertCreated();

        return $this->submit(['p1.s1', 'p1.s3'])->assertCreated()->json('data.proposal_id');
    }

    private function signInAdmin(): User
    {
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/']);
        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'dc-proposals-admin@dentlegal.test', 'password' => 'password-123', 'name' => 'مشرف المكتبة']);
        $admin->assignRole('super_admin');
        $admin->forceFill(['two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()])->save();
        $this->app['auth']->forgetGuards();
        $this->actingAs($admin, 'web')->withSession([DashboardAuthController::PASSED => time()]);

        return $admin;
    }

    public function test_submitting_stores_template_text_never_the_filled_values(): void
    {
        $id = $this->customiseAndSubmit();

        $proposal = TemplateChangeProposal::query()->with('items')->findOrFail($id);
        $this->assertSame(['pending', $this->policyTemplate->id, $this->version($this->policyTemplate, 1)->id, 'اقتراح تجريبي', $this->doctor->id, $this->consentId],
            [$proposal->status->value, $proposal->template_id, $proposal->version_id, $proposal->reason, $proposal->proposed_by, $proposal->consent_id]);
        $this->assertSame([
            ['p1.s1', 1, 'description', 'en', 'Tooth {{tooth}} will be treated with care.', 'Tooth {{tooth}} will be treated over two visits.'],
            ['p1.s3', 3, 'benefits', 'ar', 'يحافظ العلاج على السن.', "يحافظ العلاج على السن.\nويخفف الألم."],
        ], $proposal->items->map(fn ($i): array => [$i->block_key, $i->section_ordinal, $i->section_type->value, $i->lang->value, $i->original_text, $i->proposed_text])->all());

        $event = ConsentEvent::query()->where('consent_id', $this->consentId)->where('event', 'proposal_submitted')->sole();
        $this->assertSame(['items_count' => 2, 'proposal_id' => $id, 'template_id' => $this->policyTemplate->id], collect($event->metadata)->sortKeys()->all());
        // Nothing patient-related travels: the patient's name is nowhere in the proposal.
        $this->assertStringNotContainsString('مريض تجريبي', json_encode($proposal->toArray() + ['items' => $proposal->items->toArray()], JSON_UNESCAPED_UNICODE) ?: '');
    }

    public function test_appended_text_keeps_the_template_placeholders(): void
    {
        $this->customise([['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'ثم تركيب تاج على السن 36.']])->assertCreated();
        $id = $this->submit(['p1.s1'], null)->assertCreated()->json('data.proposal_id');

        $item = TemplateChangeProposal::query()->findOrFail($id)->items()->sole();
        $this->assertSame("سيتم علاج السن {{tooth}} بعناية.\nثم تركيب تاج على السن {{tooth}}.", $item->proposed_text);
        $this->assertNull(TemplateChangeProposal::query()->findOrFail($id)->reason);
    }

    public function test_only_changed_template_blocks_of_one_template_can_be_proposed(): void
    {
        $this->customise([
            ['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'إضافة.'],
            ['op' => 'add_block', 'after_key' => 'p1.s5', 'body_ar' => 'ملاحظة.'],
        ])->assertCreated();

        $this->submit(['p1.s1', 'x1', 'p1.s2', 'p9.s1'])->assertStatus(422)->assertJsonPath('error.details.codes', [
            'block_keys.1' => ['not_proposable'], 'block_keys.2' => ['unchanged'], 'block_keys.3' => ['not_found'],
        ]);
        $this->submit([])->assertStatus(422)->assertJsonPath('error.details.codes.block_keys', ['required']);
        $this->submit(['p1.s1', 'p1.s1'])->assertStatus(422);

        // Two procedures from two templates: one proposal per template.
        $second = $this->procedureOf($this->specialty());
        $this->policyTemplateFor($second, 'TEST-POLICY-2');
        $twoTemplates = $this->createConsent(['procedures' => [
            ['procedure_id' => $this->policyProcedure->id, 'placeholders' => ['tooth' => '36']],
            ['procedure_id' => $second->id, 'placeholders' => ['tooth' => '37']],
        ], 'local_anaesthesia' => false])->assertCreated()->json('data.id');
        $this->customise([
            ['op' => 'append', 'key' => 'p1.s1', 'lang' => 'ar', 'text' => 'أ.'],
            ['op' => 'append', 'key' => 'p2.s1', 'lang' => 'ar', 'text' => 'ب.'],
        ], consentId: $twoTemplates)->assertCreated();
        $this->submit(['p1.s1', 'p2.s1'], consentId: $twoTemplates)->assertStatus(422)->assertJsonPath('error.details.codes.block_keys', ['mixed_templates']);
        $this->submit(['p2.s1'], consentId: $twoTemplates)->assertCreated();

        $this->assertSame(1, TemplateChangeProposal::query()->count());
    }

    public function test_the_admin_queue_lists_and_shows_proposals_with_both_texts(): void
    {
        $id = $this->customiseAndSubmit();
        $this->signInAdmin();

        $this->getJson(self::ADMIN)->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $id)->assertJsonPath('data.0.status', 'pending')->assertJsonPath('data.0.items_count', 2)
            ->assertJsonPath('data.0.template.code', 'TEST-POLICY')->assertJsonPath('data.0.version.version_no', 1)
            ->assertJsonPath('data.0.proposed_by', ['id' => $this->doctor->id, 'name' => 'د. طبيب تجريبي'])
            ->assertJsonPath('data.0.note', 'اقتراح تجريبي');
        $this->getJson(self::ADMIN.'?status=pending')->assertJsonCount(1, 'data');
        $this->getJson(self::ADMIN.'?status=accepted')->assertJsonCount(0, 'data');
        $this->getJson(self::ADMIN.'?status=maybe')->assertStatus(422);

        $detail = $this->getJson(self::ADMIN."/{$id}")->assertOk()->json('data');
        $this->assertSame('p1.s1', $detail['items'][0]['block_key']);
        $this->assertSame('Tooth {{tooth}} will be treated with care.', $detail['items'][0]['original_text']);
        $this->assertSame('Tooth {{tooth}} will be treated over two visits.', $detail['items'][0]['proposed_text']);
        $this->assertSame([
            ['op' => 'equal', 'text' => 'Tooth {{tooth}} will be treated '],
            ['op' => 'delete', 'text' => 'with care.'],
            ['op' => 'insert', 'text' => 'over two visits.'],
        ], $detail['items'][0]['diff']);
        $this->assertArrayNotHasKey('consent_id', $detail);
        $this->getJson(self::ADMIN.'/'.str_repeat('0', 8).'-0000-0000-0000-000000000000')->assertNotFound();
    }

    public function test_accepting_creates_a_draft_version_and_never_publishes(): void
    {
        $id = $this->customiseAndSubmit();
        $published = $this->version($this->policyTemplate, 1);
        $publishedBefore = [$published->getAttributes(), $published->sections()->orderBy('ordinal')->get()->map->getAttributes()->all()];
        $admin = $this->signInAdmin();

        $response = $this->postJson(self::ADMIN."/{$id}/accept", ['note' => 'مقبول للمراجعة'])->assertOk();

        $draft = $this->version($this->policyTemplate, 2);
        $response->assertJsonPath('data.status', 'accepted')->assertJsonPath('data.result_version_id', $draft->id)
            ->assertJsonPath('data.decision_note', 'مقبول للمراجعة')->assertJsonPath('data.decided_by.id', $admin->id)
            ->assertJsonPath('meta.content_problems', []);
        $this->assertSame('draft', $draft->status->value);
        $sections = $draft->sections()->orderBy('ordinal')->get();
        $this->assertSame('Tooth {{tooth}} will be treated over two visits.', $sections[0]->body_en);
        $this->assertSame('سيتم علاج السن {{tooth}} بعناية.', $sections[0]->body_ar);
        $this->assertSame("يحافظ العلاج على السن.\nويخفف الألم.", $sections[2]->body_ar);
        $this->assertSame($published->sections()->orderBy('ordinal')->pluck('edit_policy')->map->value->all(), $sections->pluck('edit_policy')->map->value->all());

        // The published version and the template's current version are untouched.
        $published->refresh();
        $this->assertSame($publishedBefore, [$published->getAttributes(), $published->sections()->orderBy('ordinal')->get()->map->getAttributes()->all()]);
        $this->assertSame($published->id, $this->policyTemplate->refresh()->current_version_id);
        $this->assertSame(0, TemplateVersion::query()->where('template_id', $this->policyTemplate->id)->where('status', 'published')->where('id', '!=', $published->id)->count());

        $this->postJson(self::ADMIN."/{$id}/accept")->assertStatus(409)->assertJsonPath('error.code', 'proposal_not_pending')->assertJsonPath('error.details.status', 'accepted');
        $this->postJson(self::ADMIN."/{$id}/reject")->assertStatus(409)->assertJsonPath('error.code', 'proposal_not_pending');
    }

    public function test_accepting_while_a_draft_exists_is_refused_and_changes_nothing(): void
    {
        $id = $this->customiseAndSubmit();
        $existing = app(TemplateLibrary::class)->newVersion($this->policyTemplate);
        $this->signInAdmin();

        $this->postJson(self::ADMIN."/{$id}/accept")->assertStatus(409)
            ->assertJsonPath('error.code', 'version_draft_exists')->assertJsonPath('error.details.version_id', $existing->id);

        $this->assertSame('pending', TemplateChangeProposal::query()->findOrFail($id)->status->value);
        $this->assertSame(2, TemplateVersion::query()->where('template_id', $this->policyTemplate->id)->count());
    }

    public function test_accepting_onto_sections_that_moved_is_refused_and_leaves_no_draft(): void
    {
        $id = $this->customiseAndSubmit();
        // A newer published version where section 1 is no longer a description.
        $library = app(TemplateLibrary::class);
        $v2 = $library->newVersion($this->policyTemplate);
        $sections = $this->policySections();
        $library->replaceSections($v2, [$sections[1], $sections[0], $sections[2], $sections[3], $sections[4]]);
        $this->publishVersion($v2);
        $this->signInAdmin();

        $this->postJson(self::ADMIN."/{$id}/accept")->assertStatus(409)->assertJsonPath('error.code', 'proposal_outdated')->assertJsonPath('error.details.block_key', 'p1.s1');

        $this->assertSame(2, TemplateVersion::query()->where('template_id', $this->policyTemplate->id)->count());
        $this->assertSame('pending', TemplateChangeProposal::query()->findOrFail($id)->status->value);
    }

    public function test_rejecting_records_the_decision_only(): void
    {
        $id = $this->customiseAndSubmit();
        $admin = $this->signInAdmin();

        $this->postJson(self::ADMIN."/{$id}/reject", ['note' => 'الصياغة الحالية كافية'])->assertOk()
            ->assertJsonPath('data.status', 'rejected')->assertJsonPath('data.decision_note', 'الصياغة الحالية كافية')
            ->assertJsonPath('data.decided_by.id', $admin->id)->assertJsonPath('data.result_version_id', null);

        $this->assertSame(1, TemplateVersion::query()->where('template_id', $this->policyTemplate->id)->count());
        $this->getJson(self::ADMIN.'?status=rejected')->assertJsonCount(1, 'data');
        $this->postJson(self::ADMIN."/{$id}/reject", ['note' => str_repeat('x', 501)])->assertStatus(422);
    }

    public function test_the_queue_is_for_portal_admins_only(): void
    {
        $id = $this->customiseAndSubmit();

        // The doctor's app token never reaches the admin routes.
        foreach (['get' => self::ADMIN, 'show' => self::ADMIN."/{$id}", 'accept' => self::ADMIN."/{$id}/accept", 'reject' => self::ADMIN."/{$id}/reject"] as $what => $url) {
            $status = $what === 'get' || $what === 'show' ? $this->getJson($url)->status() : $this->postJson($url)->status();
            $this->assertContains($status, [401, 403], $what);
        }
        // An admin without the session's two-factor step is refused too.
        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'dc-proposals-2fa@dentlegal.test']);
        $admin->assignRole('super_admin');
        $this->app['auth']->forgetGuards();
        Sanctum::actingAs($admin, ['*']);
        $this->assertContains($this->getJson(self::ADMIN)->status(), [401, 403]);

        $this->assertSame('pending', TemplateChangeProposal::query()->findOrFail($id)->status->value);
    }
}
