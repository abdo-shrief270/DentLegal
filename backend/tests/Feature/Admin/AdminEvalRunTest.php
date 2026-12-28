<?php

namespace Tests\Feature\Admin;

use App\Modules\Admin\Jobs\RunEval;
use App\Modules\Admin\Models\EvalCandidate;
use App\Modules\Admin\Models\EvalRun;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Tests\TestCase;

/** «التقييم الآلي»: eval runs from the dashboard, their cost cap, progress, results and comparison. Synthetic data. */
class AdminEvalRunTest extends TestCase
{
    private const SETS = ['sets' => [
        ['name' => 'consult_v1', 'kind' => 'consult', 'verified' => false, 'items' => 50, 'routes' => ['retrieve', 'consult']],
        ['name' => 'pii_v1', 'kind' => 'pii', 'verified' => false, 'items' => 30, 'routes' => ['pii']],
    ], 'targets' => ['citation_validity' => ['target' => 0.98, 'higher_is_better' => true]], 'tolerance' => 0.02];

    protected function setUp(): void
    {
        parent::setUp();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/']);
        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test', 'password' => 'password-123',
            'two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()]);
        $admin->assignRole('super_admin');
        $this->actingAs($admin->refresh(), 'web')->withSession([DashboardAuthController::PASSED => time()]);
    }

    /** @param  array<string, mixed>  $summary */
    private function stream(array $summary, float $cost = 0.0): string
    {
        $total = (int) $summary['items'];

        return implode("\n", [
            json_encode(['type' => 'partial', 'text' => json_encode(['done' => 0, 'total' => $total, 'cost_usd' => 0])]),
            json_encode(['type' => 'partial', 'text' => json_encode(['done' => $total, 'total' => $total, 'cost_usd' => $cost])]),
            json_encode(['type' => 'result', 'data' => [
                'summary' => [...$summary, 'cost_usd' => $cost], 'verified' => false, 'model' => null, 'effort' => null,
                'items' => [['id' => 'c01', 'ok' => false, 'detail' => 'gold HPPL 21 not cited', 'data' => []]],
                'notes' => ['models: embedder `bge-m3`'], 'report' => "# Eval report — consult_v1\n",
            ]]),
        ])."\n";
    }

    public function test_the_page_lists_sets_runs_defaults_and_the_admins_questions_as_a_set(): void
    {
        Http::fake(['ai-svc.test/v1/eval/sets' => Http::response(self::SETS)]);
        EvalCandidate::query()->create(['question' => 'هل يجوز إفشاء سر المريض للجهة المختصة؟', 'answerable' => true, 'gold' => [['source' => 'HPPL', 'article' => 21]]]);

        $d = $this->getJson('/api/v1/admin/evals')->assertOk()->json('data');

        $this->assertSame(['consult_v1', 'pii_v1', 'feedback'], array_column($d['sets'], 'name'));
        $this->assertSame(1, $d['sets'][2]['items']);
        $this->assertSame(0.98, $d['targets']['citation_validity']['target']);
        $this->assertArrayHasKey('model', $d['defaults']['consult']);
        $this->assertFalse($d['ai_unavailable']);
    }

    public function test_a_free_run_streams_progress_and_keeps_the_result(): void
    {
        $summary = ['set' => 'consult_v1', 'route' => 'retrieve', 'label' => '', 'items' => 10, 'passed' => 9, 'skipped' => 0, 'metrics' => ['recall@8' => 0.9]];
        Http::fake([
            'ai-svc.test/v1/eval/sets' => Http::response(self::SETS),
            'ai-svc.test/v1/eval/run' => Http::response($this->stream($summary), 200, ['Content-Type' => 'application/x-ndjson']),
        ]);

        $id = $this->postJson('/api/v1/admin/evals', ['dataset' => 'consult_v1', 'route' => 'retrieve', 'limit' => 10])->assertStatus(202)->json('data.id');

        $run = $this->getJson("/api/v1/admin/evals/{$id}")->assertOk()->json('data');
        $this->assertSame('succeeded', $run['status']);
        $this->assertSame([10, 10, 9], [$run['items_total'], $run['items_done'], $run['passed']]);
        $this->assertSame(0.9, $run['metrics']['recall@8']);
        $this->assertSame('gold HPPL 21 not cited', $run['items'][0]['detail']);
        $this->assertStringStartsWith('# Eval report', $run['report']);
        Http::assertSent(fn (Request $r) => $r->url() === 'http://ai-svc.test/v1/eval/run' && $r['set'] === 'consult_v1' && $r['limit'] === 10 && ! isset($r['max_cost_usd']));
        $this->assertSame(0, DB::table('ai_runs')->where('run_type', 'eval')->count()); // nothing spent, nothing recorded
    }

    public function test_a_paid_run_needs_an_approved_cap_and_its_spend_counts_as_ai_cost(): void
    {
        $summary = ['set' => 'consult_v1', 'route' => 'consult', 'label' => 'sonnet-5-5-low', 'items' => 5, 'passed' => 4, 'skipped' => 1, 'metrics' => ['citation_validity' => 0.99]];
        Http::fake([
            'ai-svc.test/v1/eval/sets' => Http::response(self::SETS),
            'ai-svc.test/v1/eval/run' => Http::response($this->stream($summary, 0.21), 200, ['Content-Type' => 'application/x-ndjson']),
        ]);

        $this->postJson('/api/v1/admin/evals', ['dataset' => 'consult_v1', 'route' => 'consult', 'limit' => 5])
            ->assertUnprocessable()->assertJsonValidationErrors(['model', 'effort', 'max_cost_usd']);
        $this->postJson('/api/v1/admin/evals', ['dataset' => 'pii_v1', 'route' => 'consult', 'model' => 'claude-sonnet-5-5', 'effort' => 'low', 'max_cost_usd' => 1])
            ->assertStatus(422)->assertJsonPath('error.code', 'eval_route_mismatch');

        $estimate = $this->getJson('/api/v1/admin/evals/estimate?route=consult&model=claude-sonnet-5-5&items=5')->assertOk()->json('data');
        // Nothing ran yet: the §5.14 target per item; the suggested cap is half as much again, at least $0.50.
        $this->assertSame(['target', 0.25, 0.5], [$estimate['basis'], $estimate['estimated_cost_usd'], $estimate['suggested_cap_usd']]);

        $id = $this->postJson('/api/v1/admin/evals', ['dataset' => 'consult_v1', 'route' => 'consult', 'limit' => 5,
            'model' => 'claude-sonnet-5-5', 'effort' => 'low', 'max_cost_usd' => $estimate['suggested_cap_usd']])->assertStatus(202)->json('data.id');

        Http::assertSent(fn (Request $r) => $r->url() === 'http://ai-svc.test/v1/eval/run'
            && $r['llm'] === ['model' => 'claude-sonnet-5-5', 'effort' => 'low'] && $r['max_cost_usd'] === 0.5);
        $run = EvalRun::query()->findOrFail($id);
        $this->assertSame(['succeeded', 1, '0.210000'], [$run->status, $run->skipped, $run->cost_usd]);
        $this->assertSame(0.21, (float) DB::table('ai_runs')->where('run_type', 'eval')->where('subject_id', $id)->value('cost_usd'));
        // The next estimate for this model uses what the run actually cost per item run (0.21 over 4).
        $next = $this->getJson('/api/v1/admin/evals/estimate?route=consult&model=claude-sonnet-5-5&items=4')->json('data');
        $this->assertSame(['last_eval', 0.21], [$next['basis'], $next['estimated_cost_usd']]);
    }

    public function test_only_one_run_at_a_time_and_a_failed_run_keeps_what_it_spent(): void
    {
        Http::fake(['ai-svc.test/v1/eval/sets' => Http::response(self::SETS)]);
        EvalRun::query()->create(['dataset' => 'pii_v1', 'route' => 'pii', 'status' => 'running']);
        $this->postJson('/api/v1/admin/evals', ['dataset' => 'pii_v1', 'route' => 'pii'])->assertStatus(409)->assertJsonPath('error.code', 'eval_running');
        EvalRun::query()->update(['status' => 'failed']);

        $lines = implode("\n", [
            json_encode(['type' => 'partial', 'text' => json_encode(['done' => 1, 'total' => 5, 'cost_usd' => 0.05])]),
            json_encode(['type' => 'error', 'status' => 503, 'error' => ['code' => 'ai_unavailable', 'retryable' => true]]),
        ])."\n";
        Http::fake(['ai-svc.test/v1/eval/run' => Http::response($lines, 200, ['Content-Type' => 'application/x-ndjson'])]);
        $id = $this->postJson('/api/v1/admin/evals', ['dataset' => 'consult_v1', 'route' => 'consult', 'model' => 'claude-sonnet-5-5', 'effort' => 'low', 'max_cost_usd' => 1])
            ->assertStatus(202)->json('data.id');

        $run = EvalRun::query()->findOrFail($id);
        $this->assertSame('failed', $run->status);
        $this->assertStringStartsWith('ai_unavailable', (string) $run->error);
        $this->assertSame(0.05, (float) DB::table('ai_runs')->where('subject_id', $id)->value('cost_usd'));
    }

    public function test_two_runs_of_the_same_set_and_route_compare(): void
    {
        $a = EvalRun::query()->create(['dataset' => 'consult_v1', 'route' => 'consult', 'status' => 'succeeded', 'summary' => ['set' => 'consult_v1', 'route' => 'consult', 'metrics' => ['citation_validity' => 0.99]]]);
        $b = EvalRun::query()->create(['dataset' => 'consult_v1', 'route' => 'consult', 'status' => 'succeeded', 'summary' => ['set' => 'consult_v1', 'route' => 'consult', 'metrics' => ['citation_validity' => 0.9]]]);
        $other = EvalRun::query()->create(['dataset' => 'pii_v1', 'route' => 'pii', 'status' => 'succeeded', 'summary' => ['set' => 'pii_v1', 'route' => 'pii', 'metrics' => []]]);
        Http::fake(['ai-svc.test/v1/eval/compare' => Http::response(['rows' => [['metric' => 'citation_validity', 'worse' => true]], 'regressions' => ['citation_validity'], 'b_is_worse' => true, 'cost_ratio' => null])]);

        $d = $this->getJson("/api/v1/admin/evals/compare?a={$a->id}&b={$b->id}")->assertOk()->json('data');

        $this->assertTrue($d['b_is_worse']);
        $this->assertSame([$a->id, $b->id], [$d['a']['id'], $d['b']['id']]);
        Http::assertSent(fn (Request $r) => $r['before']['metrics']['citation_validity'] === 0.99);
        $this->getJson("/api/v1/admin/evals/compare?a={$a->id}&b={$other->id}")->assertStatus(422)->assertJsonPath('error.code', 'eval_not_comparable');
    }

    public function test_a_batch_runs_each_setting_in_turn_and_a_failed_one_does_not_stop_the_rest(): void
    {
        $summary = ['set' => 'consult_v1', 'route' => 'consult', 'label' => '', 'items' => 5, 'passed' => 4, 'skipped' => 0, 'metrics' => ['citation_validity' => 1.0]];
        $error = implode("\n", [
            json_encode(['type' => 'partial', 'text' => json_encode(['done' => 1, 'total' => 5, 'cost_usd' => 0.02])]),
            json_encode(['type' => 'error', 'status' => 503, 'error' => ['code' => 'ai_unavailable', 'retryable' => true]]),
        ])."\n";
        Http::fake([
            'ai-svc.test/v1/eval/sets' => Http::response(self::SETS),
            'ai-svc.test/v1/eval/run' => Http::sequence()
                ->push($this->stream($summary, 0.2), 200, ['Content-Type' => 'application/x-ndjson'])
                ->push($error, 200, ['Content-Type' => 'application/x-ndjson'])
                ->push($this->stream($summary, 0.1), 200, ['Content-Type' => 'application/x-ndjson']),
        ]);
        $configs = [
            ['model' => 'claude-opus-5-5', 'effort' => 'low', 'max_cost_usd' => 1],
            ['model' => 'claude-opus-5-5', 'effort' => 'medium', 'max_cost_usd' => 1],
            ['model' => 'claude-sonnet-5-5', 'effort' => 'low', 'max_cost_usd' => 0.5],
        ];

        $this->postJson('/api/v1/admin/evals/batches', ['dataset' => 'consult_v1', 'route' => 'consult', 'limit' => 5, 'configs' => [$configs[0], $configs[0]]])
            ->assertStatus(422)->assertJsonPath('error.code', 'eval_duplicate_config');
        $this->postJson('/api/v1/admin/evals/batches', ['dataset' => 'consult_v1', 'route' => 'consult', 'configs' => [$configs[0]]])
            ->assertUnprocessable()->assertJsonValidationErrors(['configs']);
        $this->postJson('/api/v1/admin/evals/batches', ['dataset' => 'consult_v1', 'route' => 'retrieve', 'configs' => $configs])
            ->assertUnprocessable()->assertJsonValidationErrors(['route']);

        $rows = $this->postJson('/api/v1/admin/evals/batches', ['dataset' => 'consult_v1', 'route' => 'consult', 'limit' => 5, 'configs' => $configs])
            ->assertStatus(202)->json('data');

        $this->assertCount(3, $rows);
        $this->assertSame([1, 2, 3], array_column($rows, 'batch_position'));
        $this->assertCount(1, array_unique(array_column($rows, 'batch_id')));
        $runs = EvalRun::query()->orderBy('batch_position')->get();
        $this->assertSame(['succeeded', 'failed', 'succeeded'], $runs->pluck('status')->all());
        $sent = collect(Http::recorded())->map(fn (array $pair) => $pair[0])->filter(fn (Request $r) => str_ends_with($r->url(), '/v1/eval/run'))->values();
        $this->assertSame(
            [['claude-opus-5-5', 'low', 1.0], ['claude-opus-5-5', 'medium', 1.0], ['claude-sonnet-5-5', 'low', 0.5]],
            $sent->map(fn (Request $r) => [$r['llm']['model'], $r['llm']['effort'], (float) $r['max_cost_usd']])->all(),
        );
        $this->assertSame(0.32, round((float) DB::table('ai_runs')->where('run_type', 'eval')->sum('cost_usd'), 2));
    }

    public function test_waiting_runs_block_new_runs_and_can_be_canceled(): void
    {
        Http::fake(['ai-svc.test/v1/eval/sets' => Http::response(self::SETS)]);
        $batch = (string) Str::uuid();
        $first = EvalRun::query()->create(['batch_id' => $batch, 'batch_position' => 1, 'dataset' => 'consult_v1', 'route' => 'consult', 'status' => 'succeeded']);
        EvalRun::query()->create(['batch_id' => $batch, 'batch_position' => 2, 'dataset' => 'consult_v1', 'route' => 'consult', 'status' => 'waiting']);
        EvalRun::query()->create(['batch_id' => $batch, 'batch_position' => 3, 'dataset' => 'consult_v1', 'route' => 'consult', 'status' => 'waiting']);

        $this->postJson('/api/v1/admin/evals', ['dataset' => 'pii_v1', 'route' => 'pii'])->assertStatus(409)->assertJsonPath('error.code', 'eval_running');

        $this->postJson("/api/v1/admin/evals/batches/{$batch}/cancel")->assertOk()->assertJsonPath('data.canceled', 2);
        $this->assertSame(['succeeded', 'canceled', 'canceled'], EvalRun::query()->orderBy('batch_position')->pluck('status')->all());
        RunEval::startNext($first); // nothing left to start
        $this->assertSame(0, EvalRun::query()->where('status', 'queued')->count());
        $this->postJson('/api/v1/admin/evals/batches/'.Str::uuid().'/cancel')->assertNotFound();
    }

    public function test_several_runs_compare_against_the_first(): void
    {
        $make = fn (float $v, string $status = 'succeeded', string $set = 'consult_v1') => EvalRun::query()->create([
            'dataset' => $set, 'route' => 'consult', 'status' => $status, 'model' => 'claude-opus-5-5', 'effort' => 'low',
            'summary' => ['set' => $set, 'route' => 'consult', 'metrics' => ['citation_validity' => $v]],
        ]);
        [$a, $b, $c] = [$make(0.99), $make(0.9), $make(1.0)];
        Http::fake(['ai-svc.test/v1/eval/compare' => function (Request $r) {
            $before = $r['before']['metrics']['citation_validity'];
            $after = $r['after']['metrics']['citation_validity'];
            $worse = $after < $before - 0.02;

            return Http::response(['rows' => [['metric' => 'citation_validity', 'a' => $before, 'b' => $after, 'change' => $after - $before,
                'target' => 0.98, 'higher_is_better' => true, 'judged' => true, 'worse' => $worse]],
                'regressions' => $worse ? ['citation_validity'] : [], 'b_is_worse' => $worse, 'cost_ratio' => 0.5]);
        }]);

        $d = $this->getJson("/api/v1/admin/evals/compare-many?ids[]={$a->id}&ids[]={$b->id}&ids[]={$c->id}")->assertOk()->json('data');

        $this->assertSame([$a->id, $b->id, $c->id], array_column($d['runs'], 'id'));
        $this->assertSame('citation_validity', $d['metrics'][0]['metric']);
        $this->assertEquals([0.99, 0.9, 1.0], $d['metrics'][0]['values']);
        $this->assertSame([false, true, false], $d['metrics'][0]['worse']);
        $this->assertSame([[$b->id, true], [$c->id, false]], array_map(fn ($v) => [$v['id'], $v['is_worse']], $d['verdicts']));

        $other = $make(0.99, 'succeeded', 'pii_v1');
        $this->getJson("/api/v1/admin/evals/compare-many?ids[]={$a->id}&ids[]={$other->id}")->assertStatus(422)->assertJsonPath('error.code', 'eval_not_comparable');
        $running = $make(0.99, 'running');
        $this->getJson("/api/v1/admin/evals/compare-many?ids[]={$a->id}&ids[]={$running->id}")->assertNotFound();
        $this->getJson("/api/v1/admin/evals/compare-many?ids[]={$a->id}")->assertUnprocessable();
    }

    public function test_evals_are_for_admins_only(): void
    {
        $lawyer = User::factory()->lawyer()->create();
        $lawyer->refresh()->forceFill(['two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()])->save();
        $this->app['auth']->forgetGuards();
        $this->flushSession();
        $this->actingAs($lawyer, 'web')->withSession([DashboardAuthController::PASSED => time()]);
        $this->getJson('/api/v1/admin/evals')->assertForbidden();
        $this->postJson('/api/v1/admin/evals', ['dataset' => 'pii_v1', 'route' => 'pii'])->assertForbidden();
    }
}
