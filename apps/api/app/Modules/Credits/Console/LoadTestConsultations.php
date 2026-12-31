<?php

declare(strict_types=1);

namespace App\Modules\Credits\Console;

use App\Modules\Consultations\Actions\AskQuestion;
use App\Modules\Consultations\Models\ConsultationMessage;
use App\Modules\Credits\Models\CreditAccount;
use App\Modules\Credits\Models\CreditHold;
use App\Modules\Credits\Support\CreditLedger;
use App\Modules\Credits\Support\Credits;
use App\Modules\Identity\Enums\ConsentType;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use Database\Seeders\RoleSeeder;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Spatie\Permission\PermissionRegistrar;

/**
 * Load test of the consultation path under real concurrency (enhancement 13). Forks worker processes that ask
 * questions at the same time for a few synthetic dentists with small credit balances, against the real database,
 * Redis and locks. ai-svc is not called: the AI step is simulated by charging a random cost within the hold, as the
 * answer job does. Half the requests are double taps (two workers send the same Idempotency-Key at once).
 *
 * Then it checks what must hold whatever the timing: no credits held once everything has finished, no account over
 * its balance, every charge in the ledger matches the account, one question per idempotency key, every hold closed.
 * Exit code 1 if any check fails. Synthetic users only (…@loadtest.invalid), deleted afterwards unless --keep (their
 * audit entries stay: the log is append-only).
 *
 * --scratch runs against the `loadtest` database (config/database.php), wiped and migrated first, with its own cache
 * keys: how the dashboard's «اختبار الحمل» runs it on the production server without touching live data. Without
 * --scratch it refuses to run in production. --json writes the results for the dashboard.
 */
final class LoadTestConsultations extends Command
{
    protected $signature = 'loadtest:consultations
        {--dentists=4 : synthetic dentists}
        {--workers=12 : concurrent processes}
        {--requests=40 : questions per worker}
        {--credits=300 : starting credits per dentist (a question holds 75)}
        {--keep : keep the synthetic data for inspection}
        {--scratch : run against the wiped `loadtest` database instead of the live one}
        {--json= : also write the results to this file as JSON}';

    protected $description = 'Concurrent consultation requests against the real database: credit holds, idempotency and ledger invariants';

    /** @var array<string, mixed> */
    private array $results = [];

    public function handle(): int
    {
        if ($this->option('scratch')) {
            if (! $this->useScratchDatabase()) {
                return self::FAILURE;
            }
        } elseif (app()->isProduction()) {
            $this->error('Refusing to run in production (use --scratch).');

            return self::FAILURE;
        }
        if (! function_exists('pcntl_fork')) {
            $this->error('The pcntl extension is required.');

            return self::FAILURE;
        }
        $run = Str::lower(Str::random(6));
        $dentists = $this->makeDentists($run, max(1, (int) $this->option('dentists')), (int) $this->option('credits'));
        $workers = max(1, (int) $this->option('workers'));
        $requests = max(1, (int) $this->option('requests'));
        $this->info("Run {$run}: {$workers} workers × {$requests} questions over ".count($dentists).' dentists…');

        $dir = storage_path("app/loadtest-{$run}");
        @mkdir($dir, 0700, true);
        // Forked workers must not share the parent's sockets: drop them here, each process opens its own.
        DB::disconnect();
        $this->dropRedisConnections();
        $started = microtime(true);
        $pids = [];
        for ($w = 0; $w < $workers; $w++) {
            $pid = pcntl_fork();
            if ($pid === 0) {
                $this->worker($w, $requests, $dentists, $run, "{$dir}/{$w}.json");
                exit(0);
            }
            $pids[] = $pid;
        }
        foreach ($pids as $pid) {
            pcntl_waitpid($pid, $status);
        }
        $elapsed = microtime(true) - $started;
        DB::reconnect();

        $results = array_map(fn (string $f): array => (array) json_decode((string) file_get_contents($f), true), glob("{$dir}/*.json") ?: []);
        array_map('unlink', glob("{$dir}/*.json") ?: []);
        @rmdir($dir);
        $ok = $this->report($results, $elapsed, $workers * $requests) & $this->check($dentists);

        if (! $this->option('keep')) {
            $this->cleanUp($dentists);
        }
        $json = $this->option('json');
        if (is_string($json) && $json !== '') {
            file_put_contents($json, (string) json_encode([...$this->results, 'passed' => (bool) $ok], JSON_UNESCAPED_UNICODE));
        }

        return $ok ? self::SUCCESS : self::FAILURE;
    }

    /**
     * Points this process (and the workers it forks) at the `loadtest` database, wiped and migrated, with cache and
     * permission keys of its own. Refuses when that database is the live one.
     */
    private function useScratchDatabase(): bool
    {
        $live = (string) config('database.connections.'.config('database.default').'.database');
        $scratch = (string) config('database.connections.loadtest.database');
        if ($scratch === '' || $scratch === $live) {
            $this->error("The loadtest database ({$scratch}) must not be the live one ({$live}).");

            return false;
        }
        config([
            'database.default' => 'loadtest',
            'cache.prefix' => 'loadtest-cache-',
            'permission.cache.key' => 'spatie.permission.cache.loadtest',
        ]);
        DB::setDefaultConnection('loadtest');
        app('cache')->forgetDriver(config('cache.default'));
        app(PermissionRegistrar::class)->initializeCache();

        $this->info("Preparing the scratch database {$scratch}…");
        if ($this->callSilently('migrate:fresh', ['--database' => 'loadtest', '--force' => true]) !== self::SUCCESS
            || $this->callSilently('db:seed', ['--class' => RoleSeeder::class, '--database' => 'loadtest', '--force' => true]) !== self::SUCCESS) {
            $this->error('Could not prepare the scratch database.');

            return false;
        }

        return true;
    }

    /** @return list<string> user ids */
    private function makeDentists(string $run, int $n, int $credits): array
    {
        $ids = [];
        $actor = User::query()->create(['name' => 'Load test admin', 'email' => "admin-{$run}@loadtest.invalid", 'status' => 'active']);
        for ($i = 0; $i < $n; $i++) {
            $user = User::query()->create(['name' => "طبيب تجريبي {$i}", 'email' => "dentist-{$run}-{$i}@loadtest.invalid", 'status' => 'active']);
            $user->assignRole('dentist');
            $user->consents()->create(['type' => ConsentType::AiProcessing, 'version' => config('dentlegal.consent_versions.ai_processing'), 'granted_at' => now()]);
            app(CreditLedger::class)->setAllowance($user, Credits::toMicros($credits), $actor, 'load test');
            $ids[] = $user->id;
        }
        $actor->forceDelete();

        return $ids;
    }

    /** Every resolved Redis connection (default, cache, queue…), not just the default one. */
    private function dropRedisConnections(): void
    {
        $redis = app('redis');
        foreach (array_keys($redis->connections()) as $name) {
            $redis->purge((string) $name);
        }
    }

    /** @param list<string> $dentists */
    private function worker(int $w, int $requests, array $dentists, string $run, string $out): void
    {
        DB::reconnect();
        $this->dropRedisConnections();
        config([
            'dentlegal.consultant.per_hour' => 1_000_000, 'dentlegal.consultant.per_day' => 1_000_000,
            'dentlegal.queues.long_connection' => 'null', // the answer job is simulated below, not queued
        ]);
        mt_srand($w + 1);
        $ask = app(AskQuestion::class);
        $ledger = app(CreditLedger::class);
        $stats = ['ok' => 0, 'replayed' => 0, 'exhausted' => 0, 'errors' => 0, 'latency_ms' => []];

        for ($i = 0; $i < $requests; $i++) {
            // Even requests are double taps: every worker sends the same key for the same dentist at about the same time.
            $shared = $i % 2 === 0;
            $dentist = User::query()->findOrFail($dentists[$shared ? intdiv($i, 2) % count($dentists) : mt_rand(0, count($dentists) - 1)]);
            $key = $shared ? "lt-{$run}-{$i}" : "lt-{$run}-{$w}-{$i}";
            $t = hrtime(true);
            try {
                $answer = $ask($dentist, null, 'سؤال تجريبي لاختبار الحمل رقم '.$i, $key);
                if ($answer->wasRecentlyCreated) {
                    // What the answer job does: charge the real cost (here random, within the hold), release the rest.
                    $hold = CreditHold::forSubject($answer);
                    $ledger->usage($hold, $dentist->id, Credits::toMicros(mt_rand(1, 75)), 'consult', 'succeeded', true, $answer);
                    $ledger->release($hold);
                    $answer->update(['status' => 'answered', 'answered_at' => now()]);
                    $stats['ok']++;
                } else {
                    $stats['replayed']++;
                }
            } catch (ApiException $e) {
                if ($e->status === 402) {
                    $stats['exhausted']++;
                } else {
                    $stats['errors']++;
                    fwrite(STDERR, "worker {$w}: {$e->errorCode}\n");
                }
            } catch (\Throwable $e) {
                $stats['errors']++;
                fwrite(STDERR, "worker {$w}: ".$e::class.': '.$e->getMessage()."\n");
            }
            $stats['latency_ms'][] = (hrtime(true) - $t) / 1e6;
        }
        file_put_contents($out, json_encode($stats));
    }

    /** @param list<array<string, mixed>> $results */
    private function report(array $results, float $elapsed, int $sent): bool
    {
        $sum = fn (string $k): int => (int) array_sum(array_column($results, $k));
        $lat = array_merge(...array_map(fn (array $r): array => (array) ($r['latency_ms'] ?? []), $results));
        sort($lat);
        $at = fn (float $q): ?float => $lat === [] ? null : round((float) $lat[(int) floor($q * (count($lat) - 1))], 1);
        $p = fn (float $q): string => $at($q) === null ? '—' : number_format((float) $at($q), 1).' ms';
        $this->results['summary'] = [
            'sent' => $sent, 'answered' => $sum('ok'), 'replayed' => $sum('replayed'), 'exhausted' => $sum('exhausted'), 'errors' => $sum('errors'),
            'rps' => round($sent / max($elapsed, 0.001), 1), 'p50_ms' => $at(0.5), 'p95_ms' => $at(0.95), 'p99_ms' => $at(0.99), 'seconds' => round($elapsed, 1),
        ];
        $this->table(['sent', 'answered', 'double taps returned the same answer', 'out of credits (402)', 'errors', 'req/s', 'p50', 'p95', 'p99'], [[
            $sent, $sum('ok'), $sum('replayed'), $sum('exhausted'), $sum('errors'), number_format($sent / max($elapsed, 0.001), 1), $p(0.5), $p(0.95), $p(0.99),
        ]]);

        return $sum('errors') === 0;
    }

    /** @param list<string> $dentists */
    private function check(array $dentists): bool
    {
        $checks = [];
        foreach ($dentists as $id) {
            $a = CreditAccount::query()->where('user_id', $id)->firstOrFail();
            $charged = -(int) DB::table('credit_transactions')->where('user_id', $id)->where('type', 'usage')->sum(DB::raw('allowance_delta_micros + addon_delta_micros'));
            $checks[] = ['no credits left held', $a->held_micros === 0];
            $checks[] = ['usage within the balance', $a->allowance_used_micros <= $a->allowance_micros && $a->addon_used_micros <= $a->addon_micros];
            $checks[] = ['ledger matches the account', $charged === $a->allowance_used_micros + $a->addon_used_micros];
            $checks[] = ['every hold closed', ! CreditHold::query()->where('user_id', $id)->where('status', 'active')->exists()];
        }
        $dupes = ConsultationMessage::query()->where('role', 'user')->whereNotNull('idempotency_key')
            ->whereHas('consultation', fn ($q) => $q->whereIn('user_id', $dentists))
            ->groupBy('idempotency_key')->havingRaw('count(*) > 1')->count('idempotency_key');
        $checks[] = ['one question per idempotency key', $dupes === 0];

        $rows = [];
        foreach ($checks as [$name, $pass]) {
            $rows[$name] = ($rows[$name] ?? true) && $pass;
        }
        $this->table(['check', 'result'], array_map(fn (string $n, bool $p): array => [$n, $p ? 'OK' : 'FAIL'], array_keys($rows), $rows));
        $this->results['checks'] = array_map(fn (string $n, bool $p): array => ['name' => $n, 'pass' => $p], array_keys($rows), $rows);

        return ! in_array(false, $rows, true);
    }

    /** @param list<string> $dentists */
    private function cleanUp(array $dentists): void
    {
        DB::transaction(function () use ($dentists): void {
            // The audit log is append-only: its load-test entries stay, attributed to the deleted synthetic users.
            foreach (['credit_transactions', 'credit_holds', 'credit_accounts', 'consultations', 'consents'] as $table) {
                DB::table($table)->whereIn('user_id', $dentists)->delete();
            }
            User::query()->whereIn('id', $dentists)->forceDelete();
        });
    }
}
