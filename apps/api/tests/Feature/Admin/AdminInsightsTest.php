<?php

namespace Tests\Feature\Admin;

use App\Modules\Cases\Models\DentalCase;
use App\Modules\Consultations\Models\Consultation;
use App\Modules\Consultations\Models\ConsultationMessage;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Mail;
use Illuminate\Support\Str;
use Tests\TestCase;

/** «تكاليف الذكاء الاصطناعي», the spend limit and its alert, «زمن المراجعة», and eval questions from ratings. Synthetic data. */
class AdminInsightsTest extends TestCase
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

    private function aiRun(string $type, string $model, float $cost, ?string $userId = null, ?\DateTimeInterface $at = null): int
    {
        return (int) DB::table('ai_runs')->insertGetId([
            'run_type' => $type, 'status' => 'succeeded', 'model_served' => $model, 'cost_usd' => $cost, 'user_id' => $userId,
            'input_tokens' => 1000, 'output_tokens' => 2000, 'cache_read_tokens' => 3000, 'cache_write_tokens' => 0, 'created_at' => $at ?? now(),
        ]);
    }

    public function test_costs_by_day_use_model_and_dentist(): void
    {
        $dentist = User::factory()->create(['name' => 'د. تجريبي']);
        $this->aiRun('consult', 'claude-opus-5-5', 0.06, $dentist->id);
        $this->aiRun('case_analysis', 'claude-opus-5-5', 0.30, $dentist->id);
        $this->aiRun('case_draft', 'claude-sonnet-5-5', 0.10, null, now()->subDays(2));
        $this->aiRun('consult', 'claude-opus-5-5', 5.00, null, now()->subDays(40)); // outside 30 days

        $d = $this->getJson('/api/v1/admin/ai-costs?range=30d')->assertOk()->json('data');

        $this->assertSame(0.46, $d['total_usd']);
        $this->assertSame(3, $d['runs']);
        $this->assertCount(30, $d['daily']);
        $this->assertSame(0.36, end($d['daily'])['cost_usd']);
        $this->assertSame(['case_analysis', 'case_draft', 'consult'], array_column($d['by_use'], 'key'));
        $this->assertSame(['claude-opus-5-5', 'claude-sonnet-5-5'], array_column($d['by_model'], 'key'));
        $this->assertSame('د. تجريبي', $d['top_dentists'][0]['name']);
        $this->assertSame(0.36, $d['top_dentists'][0]['cost_usd']);
        $this->assertSame(0.75, $d['cache_hit_rate']);
        $this->assertEquals(20.0, $d['spend_limit']['daily_limit_usd']);
    }

    public function test_admins_set_the_daily_limit_and_the_alert_fires_once_per_threshold(): void
    {
        Mail::fake();
        Http::fake();
        config(['dentlegal.ai_health.recipients' => ['ops@dentlegal.test'], 'dentlegal.ai_health.webhook_url' => 'https://hooks.test/x']);
        $this->putJson('/api/v1/admin/ai-spend-limit', ['daily_limit_usd' => 0])->assertUnprocessable();
        $this->putJson('/api/v1/admin/ai-spend-limit', ['daily_limit_usd' => 10])->assertOk()
            ->assertJsonPath('data.daily_limit_usd', 10)->assertJsonPath('data.updated_by', $this->admin->name);
        $this->assertDatabaseHas('audit_logs', ['action' => 'ai.spend_limit_updated']);

        $this->aiRun('case_analysis', 'claude-opus-5-5', 7.0);
        $this->artisan('ai:spend-alert')->assertSuccessful();
        Mail::assertSentCount(0); // 70%: nothing yet

        $this->aiRun('case_draft', 'claude-opus-5-5', 1.5);
        $this->artisan('ai:spend-alert')->assertSuccessful();
        $this->artisan('ai:spend-alert')->assertSuccessful();
        Http::assertSentCount(1); // 85%: one warning, not repeated

        $this->aiRun('case_draft', 'claude-opus-5-5', 2.0);
        $this->artisan('ai:spend-alert')->assertSuccessful();
        Http::assertSentCount(2);
        Http::assertSent(fn ($r) => str_contains((string) $r['text'], 'تجاوز'));
        $this->getJson('/api/v1/admin/ai-spend-limit')->assertOk()->assertJsonPath('data.today_usd', 10.5)->assertJsonPath('data.used_share', 1.05);
    }

    public function test_review_times_queue_and_lawyers(): void
    {
        $lawyer = User::factory()->create(['name' => 'المحامي التجريبي']);
        $approved = DentalCase::factory()->create(['status' => 'approved', 'submitted_for_review_at' => now()->subHours(30)]);
        DB::table('drafts')->insert(['id' => (string) Str::uuid7(), 'case_id' => $approved->id, 'status' => 'approved', 'reviewer_id' => $lawyer->id,
            'claimed_at' => now()->subHours(26), 'approved_at' => now()->subHours(20), 'created_at' => now(), 'updated_at' => now()]);
        $waiting = DentalCase::factory()->create(['status' => 'lawyer_review', 'submitted_for_review_at' => now()->subHours(5)]);
        DB::table('drafts')->insert(['id' => (string) Str::uuid7(), 'case_id' => $waiting->id, 'status' => 'ai_generated', 'created_at' => now(), 'updated_at' => now()]);

        $d = $this->getJson('/api/v1/admin/stats/review-times')->assertOk()->json('data');

        $this->assertSame(1, $d['approved']);
        $this->assertEquals(4.0, $d['hours_to_claim']['p50']);
        $this->assertEquals(10.0, $d['hours_to_approve']['p50']);
        $this->assertEquals(['waiting' => 1, 'in_review' => 0, 'oldest_waiting_hours' => 5.0], $d['queue']);
        $this->assertEquals([['id' => $lawyer->id, 'name' => 'المحامي التجريبي', 'approved' => 1, 'review_hours_p50' => 6.0, 'total_hours_p50' => 10.0]], $d['lawyers']);
    }

    public function test_ratings_link_to_their_ai_run_and_become_synthetic_eval_questions(): void
    {
        $dentist = User::factory()->create();
        $runId = $this->aiRun('consult', 'claude-opus-5-5', 0.05, $dentist->id);
        $c = Consultation::query()->create(['user_id' => $dentist->id, 'title' => 'سؤال', 'last_message_at' => now()]);
        $q = ConsultationMessage::query()->create(['consultation_id' => $c->id, 'role' => 'user', 'text_masked' => 'سؤال تجريبي عن السرية؟']);
        $a = ConsultationMessage::query()->create(['consultation_id' => $c->id, 'role' => 'assistant', 'reply_to_id' => $q->id, 'status' => 'answered',
            'answer_json' => ['paragraphs' => []], 'ai_run_id' => $runId, 'answered_at' => now()]);
        $ratingId = (string) Str::uuid7();
        DB::table('ratings')->insert(['id' => $ratingId, 'user_id' => $dentist->id, 'target_type' => 'consultation_message', 'target_id' => $a->id,
            'useful' => false, 'created_at' => now(), 'updated_at' => now()]);

        $this->getJson('/api/v1/admin/ratings')->assertOk()->assertJsonPath('data.0.ai_run_id', (string) $runId);
        $this->getJson("/api/v1/admin/ai-runs?id={$runId}")->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', (string) $runId);

        $this->postJson('/api/v1/admin/eval-candidates', ['question' => 'قصير', 'answerable' => true])->assertUnprocessable();
        $this->postJson('/api/v1/admin/eval-candidates', ['rating_id' => $ratingId, 'topic' => 'confidentiality', 'answerable' => true,
            'question' => 'هل يجوز للطبيب كشف سر المريض للدفاع عن نفسه أمام اللجنة؟', 'gold' => [['source' => 'HPPL', 'article' => 21]]])->assertCreated();
        $this->postJson('/api/v1/admin/eval-candidates', ['answerable' => false, 'question' => 'ما أفضل نوع من الحشوات التجميلية؟', 'gold' => []])->assertCreated();
        $this->getJson('/api/v1/admin/eval-candidates')->assertOk()->assertJsonCount(2, 'data');

        $yaml = $this->get('/api/v1/admin/eval-candidates/export')->assertOk()->assertHeader('Content-Type', 'application/yaml; charset=utf-8')->getContent();
        $this->assertStringContainsString("kind: consult\nverified: false\nitems:\n  - id: f01\n    topic: \"confidentiality\"", (string) $yaml);
        $this->assertStringContainsString('    gold: [{source: "HPPL", article: 21}]', (string) $yaml);
        $this->assertStringContainsString("  - id: f02\n    topic: \"feedback\"\n    question: \"ما أفضل نوع من الحشوات التجميلية؟\"\n    answerable: false\n    gold: []", (string) $yaml);
    }
}
