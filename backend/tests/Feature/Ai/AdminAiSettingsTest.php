<?php

namespace Tests\Feature\Ai;

use App\Modules\Ai\AiService;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Tests\TestCase;

/** Admins pick the Claude model and effort per use; every ai-svc request carries the current choice. */
class AdminAiSettingsTest extends TestCase
{
    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/']);
        $this->admin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test', 'password' => 'password-123',
            'two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()]);
        $this->admin->assignRole('super_admin');
        $this->actingAs($this->admin->refresh(), 'web')->withSession([DashboardAuthController::PASSED => time()]);
    }

    public function test_lists_each_use_with_its_defaults_and_the_model_catalog(): void
    {
        $body = $this->getJson('/api/v1/admin/ai-settings')->assertOk()->json('data');

        $this->assertSame(['consult', 'case_followup', 'case_analysis', 'case_draft', 'kb_transcribe'], array_column($body['uses'], 'use'));
        $this->assertSame('claude-opus-5-5', $body['uses'][2]['model']);
        $this->assertSame('high', $body['uses'][2]['effort']);
        $this->assertFalse($body['uses'][2]['customised']);
        $this->assertContains('claude-fable-5-2', array_column($body['models'], 'id'));
        $this->assertSame(['low', 'medium', 'high', 'xhigh', 'max'], $body['efforts']);
    }

    public function test_a_change_is_stored_audited_and_sent_with_the_next_request(): void
    {
        $this->putJson('/api/v1/admin/ai-settings/case_draft', ['model' => 'claude-fable-5-2', 'effort' => 'max'])->assertOk()
            ->assertJsonPath('data.model', 'claude-fable-5-2')
            ->assertJsonPath('data.customised', true)
            ->assertJsonPath('data.updated_by', $this->admin->id);
        $this->putJson('/api/v1/admin/ai-settings/consult', ['model' => 'claude-sonnet-5-5', 'effort' => 'medium'])->assertOk();
        $this->assertSame(1, DB::table('audit_logs')->where('action', 'ai.settings_updated')->whereJsonContains('metadata->use', 'case_draft')->count());

        Http::fake(['ai-svc.test/*' => Http::response(['status' => 'ok'])]);
        $ai = app(AiService::class);
        $ai->draftCase([], [], [], []);
        $ai->consult('سؤال', []);
        $ai->analyzeCase([], []);

        Http::assertSent(fn (Request $r) => str_ends_with($r->url(), '/v1/case/draft') && $r['llm'] === ['model' => 'claude-fable-5-2', 'effort' => 'max']);
        Http::assertSent(fn (Request $r) => str_ends_with($r->url(), '/v1/consult') && $r['llm'] === ['model' => 'claude-sonnet-5-5', 'effort' => 'medium']);
        Http::assertSent(fn (Request $r) => str_ends_with($r->url(), '/v1/case/analyze') && $r['llm'] === ['model' => 'claude-opus-5-5', 'effort' => 'high']);
    }

    public function test_unknown_models_efforts_and_uses_are_refused(): void
    {
        $this->putJson('/api/v1/admin/ai-settings/consult', ['model' => 'gpt-5', 'effort' => 'low'])->assertStatus(422);
        $this->putJson('/api/v1/admin/ai-settings/consult', ['model' => 'claude-opus-5-5', 'effort' => 'huge'])->assertStatus(422);
        $this->putJson('/api/v1/admin/ai-settings/poetry', ['model' => 'claude-opus-5-5', 'effort' => 'low'])->assertNotFound();
    }

    public function test_a_model_removed_from_the_list_falls_back_to_the_default(): void
    {
        DB::table('ai_settings')->insert(['use' => 'consult', 'model' => 'claude-retired', 'effort' => 'low', 'created_at' => now(), 'updated_at' => now()]);

        $this->getJson('/api/v1/admin/ai-settings')->assertOk()
            ->assertJsonPath('data.uses.0.model', 'claude-opus-5-5')
            ->assertJsonPath('data.uses.0.customised', false);
    }

    public function test_lawyers_cannot_change_ai_settings(): void
    {
        $lawyer = User::factory()->create(['phone_e164' => null, 'email' => 'lawyer@dentlegal.test', 'password' => 'password-123',
            'two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()]);
        $lawyer->assignRole('lawyer');
        $this->actingAs($lawyer->refresh(), 'web')->withSession([DashboardAuthController::PASSED => time()]);

        $this->getJson('/api/v1/admin/ai-settings')->assertForbidden();
        $this->putJson('/api/v1/admin/ai-settings/consult', ['model' => 'claude-haiku-5-5', 'effort' => 'low'])->assertForbidden();
    }
}
