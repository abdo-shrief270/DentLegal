<?php

declare(strict_types=1);

namespace App\Modules\Admin\Jobs;

use App\Modules\Admin\Models\LoadTestRun;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Process;
use Illuminate\Support\Str;
use Throwable;

/**
 * «اختبار الحمل» from the dashboard: runs `loadtest:consultations --scratch` in a separate process (it forks its own
 * workers, which a queue worker must not do) against the scratch database, and keeps the summary and the checks.
 * No AI calls, no live data: the scratch database is wiped and migrated before each run.
 */
final class RunLoadTest implements ShouldQueue
{
    use Queueable;

    public int $tries = 1;

    public int $timeout = 900;

    public function __construct(public string $runId)
    {
        $this->onQueue('ingest')->onConnection(config('dentlegal.queues.long_connection'));
    }

    public function handle(): void
    {
        $run = LoadTestRun::query()->findOrFail($this->runId);
        if ($run->status !== 'queued') {
            return;
        }
        $run->update(['status' => 'running', 'started_at' => now()]);

        $json = storage_path('app/loadtest-'.Str::random(12).'.json');
        $p = $run->params;
        $result = Process::timeout(840)->run([
            PHP_BINARY, base_path('artisan'), 'loadtest:consultations', '--scratch', '--no-ansi', "--json={$json}",
            "--dentists={$p['dentists']}", "--workers={$p['workers']}", "--requests={$p['requests']}", "--credits={$p['credits']}",
        ]);
        $report = is_file($json) ? json_decode((string) file_get_contents($json), true) : null;
        @unlink($json);
        $output = Str::limit(trim($result->output()."\n".$result->errorOutput()), 8000);

        if (! is_array($report)) {
            $run->update(['status' => 'failed', 'error' => 'the load test did not finish (exit code '.$result->exitCode().')', 'output' => $output, 'finished_at' => now()]);

            return;
        }
        $run->update([
            'status' => 'succeeded',
            'summary' => $report['summary'] ?? null,
            'checks' => $report['checks'] ?? [],
            'passed' => (bool) ($report['passed'] ?? false),
            // Kept when something failed, to see which worker errors came back.
            'output' => ($report['passed'] ?? false) ? null : $output,
            'finished_at' => now(),
        ]);
    }

    public function failed(?Throwable $e): void
    {
        LoadTestRun::query()->whereKey($this->runId)->whereIn('status', ['queued', 'running'])
            ->update(['status' => 'failed', 'error' => 'job_failed: '.($e ? class_basename($e) : 'unknown'), 'finished_at' => now()]);
    }
}
