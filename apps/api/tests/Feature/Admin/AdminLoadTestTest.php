<?php

namespace Tests\Feature\Admin;

use App\Modules\Admin\Models\LoadTestRun;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use Illuminate\Process\PendingProcess;
use Illuminate\Support\Facades\Process;
use Tests\TestCase;

/** «اختبار الحمل» from the dashboard: the command runs in its own process on the scratch database; results are kept. */
class AdminLoadTestTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/']);
        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test', 'password' => 'password-123',
            'two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()]);
        $admin->assignRole('super_admin');
        $this->actingAs($admin->refresh(), 'web')->withSession([DashboardAuthController::PASSED => time()]);
    }

    /** The command, faked: writes the JSON report it would write, from what it was asked to do. */
    private function fakeCommand(bool $passed = true, bool $writes = true): void
    {
        Process::fake(function (PendingProcess $p) use ($passed, $writes) {
            $args = (array) $p->command;
            $json = substr((string) collect($args)->first(fn ($a) => str_starts_with((string) $a, '--json=')), 7);
            if ($writes) {
                file_put_contents($json, json_encode([
                    'summary' => ['sent' => 480, 'answered' => 23, 'replayed' => 43, 'exhausted' => 414, 'errors' => 0, 'rps' => 501.1, 'p50_ms' => 14.3, 'p95_ms' => 48.8, 'p99_ms' => 141.6, 'seconds' => 1.0],
                    'checks' => [['name' => 'no credits left held', 'pass' => $passed], ['name' => 'one question per idempotency key', 'pass' => true]],
                    'passed' => $passed,
                ]));
            }

            return Process::result(output: 'Run abc: 12 workers × 40 questions', exitCode: $passed ? 0 : 1);
        });
    }

    public function test_a_run_uses_the_scratch_database_and_keeps_the_summary_and_checks(): void
    {
        $this->fakeCommand();

        $id = $this->postJson('/api/v1/admin/load-tests', ['workers' => 6, 'requests' => 20])->assertStatus(202)->json('data.id');

        Process::assertRan(fn (PendingProcess $p) => in_array('--scratch', (array) $p->command, true)
            && in_array('--workers=6', (array) $p->command, true) && in_array('--requests=20', (array) $p->command, true)
            && in_array('--dentists=4', (array) $p->command, true));
        $run = $this->getJson("/api/v1/admin/load-tests/{$id}")->assertOk()->json('data');
        $this->assertSame(['succeeded', true], [$run['status'], $run['passed']]);
        $this->assertEquals(['dentists' => 4, 'workers' => 6, 'requests' => 20, 'credits' => 300], $run['params']); // jsonb keeps its own key order
        $this->assertSame(501.1, $run['summary']['rps']);
        $this->assertCount(2, $run['checks']);
        $this->assertNull($run['output']);
        $this->assertSame('dentlegal_test_loadtest', $this->getJson('/api/v1/admin/load-tests')->json('data.database'));
    }

    public function test_a_failed_check_keeps_the_output_and_a_crash_is_reported(): void
    {
        $this->fakeCommand(passed: false);
        $id = $this->postJson('/api/v1/admin/load-tests')->assertStatus(202)->json('data.id');
        $run = LoadTestRun::query()->findOrFail($id);
        $this->assertSame(['succeeded', false], [$run->status, $run->passed]);
        $this->assertStringContainsString('12 workers', (string) $run->output);

        $this->fakeCommand(writes: false);
        $id = $this->postJson('/api/v1/admin/load-tests')->assertStatus(202)->json('data.id');
        $this->assertSame('failed', LoadTestRun::query()->findOrFail($id)->status);
    }

    public function test_limits_and_one_run_at_a_time(): void
    {
        $this->postJson('/api/v1/admin/load-tests', ['workers' => 100])->assertUnprocessable()->assertJsonValidationErrors('workers');
        LoadTestRun::query()->create(['params' => ['dentists' => 4, 'workers' => 12, 'requests' => 40, 'credits' => 300], 'status' => 'running']);
        $this->postJson('/api/v1/admin/load-tests')->assertStatus(409)->assertJsonPath('error.code', 'load_test_running');
    }

    public function test_the_command_refuses_a_scratch_database_that_is_the_live_one(): void
    {
        config(['database.connections.loadtest.database' => config('database.connections.pgsql.database')]);
        $this->artisan('loadtest:consultations', ['--scratch' => true])->expectsOutputToContain('must not be the live one')->assertFailed();
    }
}
