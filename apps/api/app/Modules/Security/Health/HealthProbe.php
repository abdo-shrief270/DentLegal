<?php

declare(strict_types=1);

namespace App\Modules\Security\Health;

use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Redis;
use Laravel\Horizon\Contracts\MasterSupervisorRepository;
use Throwable;

/**
 * The deep health check (GET /api/v1/health for the uptime monitor, and «الأمان والمراقبة» in the portal): one ok/fail
 * per component, no details (no versions, hosts or error text), so the answer is safe to show to the monitor.
 * Each check is its own public method so a test can replace one.
 */
class HealthProbe
{
    public const COMPONENTS = ['db', 'redis', 'queue', 'ai', 'docgen', 'disk'];

    /** @return array{status: 'ok'|'fail', checks: array<string, 'ok'|'fail'>, checked_at: string} */
    public function run(bool $fresh = false): array
    {
        $seconds = (int) config('dentlegal.health.cache_seconds');
        if ($fresh || $seconds <= 0) {
            return $this->measure();
        }

        /** @var array{status: 'ok'|'fail', checks: array<string, 'ok'|'fail'>, checked_at: string} */
        return Cache::remember('security:health', $seconds, fn (): array => $this->measure());
    }

    /** @return array{status: 'ok'|'fail', checks: array<string, 'ok'|'fail'>, checked_at: string} */
    private function measure(): array
    {
        $checks = [];
        foreach (self::COMPONENTS as $component) {
            try {
                $ok = (bool) $this->{$component}();
            } catch (Throwable) {
                $ok = false;
            }
            $checks[$component] = $ok ? 'ok' : 'fail';
        }

        return [
            'status' => in_array('fail', $checks, true) ? 'fail' : 'ok',
            'checks' => $checks,
            'checked_at' => now()->toIso8601ZuluString(),
        ];
    }

    public function db(): bool
    {
        return (int) DB::select('select 1 as ok')[0]->ok === 1;
    }

    public function redis(): bool
    {
        $pong = Redis::connection()->ping();

        return $pong === true || (is_string($pong) && str_contains(strtoupper($pong), 'PONG'));
    }

    /** Horizon is running (a master supervisor is registered) and no watched queue has more than the backlog limit. */
    public function queue(): bool
    {
        if (app(MasterSupervisorRepository::class)->all() === []) {
            return false;
        }
        foreach ((array) config('dentlegal.health.queues') as $pair) {
            [$connection, $queue] = array_pad(explode(':', (string) $pair, 2), 2, 'default');
            if (Queue::connection($connection)->size($queue) > (int) config('dentlegal.health.max_queue_backlog')) {
                return false;
            }
        }

        return true;
    }

    public function ai(): bool
    {
        $response = Http::connectTimeout(3)->timeout(5)->get(rtrim((string) config('dentlegal.ai_service.url'), '/').'/v1/health');

        return $response->successful() && $response->json('db') === true;
    }

    public function docgen(): bool
    {
        $response = Http::connectTimeout(3)->timeout(5)->get(rtrim((string) config('dentlegal.docgen.url'), '/').'/health');

        return $response->successful() && $response->json('status') === 'ok';
    }

    public function disk(): bool
    {
        $path = (string) config('dentlegal.health.disk_path');
        $free = @disk_free_space($path);
        $total = @disk_total_space($path);
        if ($free === false || $total === false || $total <= 0) {
            return false;
        }

        return $free / $total >= (float) config('dentlegal.health.min_free_disk_ratio');
    }
}
