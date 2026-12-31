<?php

namespace Tests\Feature\Security;

use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use App\Modules\Security\Health\HealthProbe;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\Config;
use Illuminate\Support\Facades\Http;
use Mockery\MockInterface;
use Tests\TestCase;

/** GET /api/v1/health for the uptime monitor, and the portal's server-side snapshot. */
class DeepHealthTest extends TestCase
{
    protected function setUp(): void
    {
        parent::setUp();
        Config::set('dentlegal.health.token', 'health-test-token');
        Config::set('dentlegal.health.cache_seconds', 0);
        Config::set('dentlegal.health.min_free_disk_ratio', 0.0); // the real disk of the machine running the tests
    }

    private function services(bool $ai = true, bool $docgen = true): void
    {
        Http::fake([
            'ai-svc.test/v1/health' => $ai ? Http::response(['status' => 'ok', 'db' => true, 'models' => ['llm' => 'x']]) : Http::response(['status' => 'degraded', 'db' => false]),
            'docgen.test/health' => $docgen ? Http::response(['status' => 'ok', 'mode' => 'docgen']) : Http::response('down', 502),
        ]);
    }

    /** Redis and Horizon aren't running in the test environment: they are replaced; the rest is real. */
    private function probe(bool $redis = true, bool $queue = true, bool $ai = true, bool $docgen = true): void
    {
        $this->services($ai, $docgen);
        $this->partialMock(HealthProbe::class, function (MockInterface $m) use ($redis, $queue): void {
            $m->shouldReceive('redis')->andReturn($redis);
            $m->shouldReceive('queue')->andReturn($queue);
        });
    }

    public function test_all_components_ok_with_the_token(): void
    {
        $this->probe();

        $res = $this->getJson('/api/v1/health', ['X-Health-Token' => 'health-test-token'])->assertOk();

        $res->assertJsonPath('status', 'ok')
            ->assertJsonPath('checks', ['db' => 'ok', 'redis' => 'ok', 'queue' => 'ok', 'ai' => 'ok', 'docgen' => 'ok', 'disk' => 'ok']);
        $this->assertSame(['status', 'checks', 'checked_at'], array_keys($res->json()));
        $this->assertStringContainsString('no-store', (string) $res->headers->get('Cache-Control'));
    }

    public function test_the_token_is_required_and_the_route_is_off_without_one(): void
    {
        $this->probe();
        $this->getJson('/api/v1/health')->assertUnauthorized();
        $this->getJson('/api/v1/health', ['X-Health-Token' => 'wrong'])->assertUnauthorized();

        Config::set('dentlegal.health.token', null);
        $this->getJson('/api/v1/health', ['X-Health-Token' => ''])->assertNotFound();
    }

    public function test_failing_components_answer_503_with_no_details(): void
    {
        $this->probe(redis: false, ai: false, docgen: false);
        Config::set('dentlegal.health.min_free_disk_ratio', 1.01); // no disk is that free

        $res = $this->getJson('/api/v1/health', ['X-Health-Token' => 'health-test-token'])->assertStatus(503);

        $res->assertJsonPath('status', 'fail')
            ->assertJsonPath('checks', ['db' => 'ok', 'redis' => 'fail', 'queue' => 'ok', 'ai' => 'fail', 'docgen' => 'fail', 'disk' => 'fail']);
        $this->assertStringNotContainsString('degraded', $res->getContent() ?: '');
    }

    public function test_an_unreachable_service_or_a_throwing_check_is_a_fail_not_an_error(): void
    {
        $this->partialMock(HealthProbe::class, function (MockInterface $m): void {
            $m->shouldReceive('redis')->andThrow(new \RuntimeException('connection refused'));
            $m->shouldReceive('queue')->andReturn(false); // Horizon not running or a backlog over the limit
        });
        Http::fake(['ai-svc.test/*' => fn () => throw new ConnectionException('timeout'), 'docgen.test/*' => Http::response(['status' => 'ok'])]);

        $this->getJson('/api/v1/health', ['X-Health-Token' => 'health-test-token'])->assertStatus(503)
            ->assertJsonPath('checks.redis', 'fail')->assertJsonPath('checks.queue', 'fail')->assertJsonPath('checks.ai', 'fail')->assertJsonPath('checks.docgen', 'ok');
    }

    public function test_the_portal_snapshot_runs_the_same_check_on_the_server(): void
    {
        $this->probe(queue: false);
        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test', 'password' => 'password-123', 'two_factor_confirmed_at' => now()]);
        $admin->assignRole('auditor');
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/'])
            ->actingAs($admin, 'web')->withSession([DashboardAuthController::PASSED => time()]);

        $this->getJson('/api/v1/admin/security/health')->assertOk()
            ->assertJsonPath('data.status', 'fail')->assertJsonPath('data.checks.queue', 'fail')->assertJsonPath('data.checks.db', 'ok');
    }
}
