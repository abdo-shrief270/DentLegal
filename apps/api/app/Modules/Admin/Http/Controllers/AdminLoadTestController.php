<?php

declare(strict_types=1);

namespace App\Modules\Admin\Http\Controllers;

use App\Modules\Admin\Jobs\RunLoadTest;
use App\Modules\Admin\Models\LoadTestRun;
use App\Modules\Audit\AuditLogger;
use App\Support\Api\ApiException;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/**
 * «اختبار الحمل»: concurrent consultation requests against the scratch database (loadtest:consultations --scratch):
 * credit holds, idempotency and ledger invariants under load. Free (no AI calls); one run at a time; the limits keep
 * a run to a minute or two of CPU on the production server.
 */
final class AdminLoadTestController
{
    public const DEFAULTS = ['dentists' => 4, 'workers' => 12, 'requests' => 40, 'credits' => 300];

    public const LIMITS = ['dentists' => [1, 20], 'workers' => [1, 24], 'requests' => [1, 200], 'credits' => [75, 5000]];

    public function index(): JsonResponse
    {
        return response()->json(['data' => [
            'runs' => LoadTestRun::query()->latest()->limit(30)->get()->map(self::row(...)),
            'defaults' => self::DEFAULTS,
            'limits' => self::LIMITS,
            'database' => (string) config('database.connections.loadtest.database'),
        ]]);
    }

    public function store(Request $request, AuditLogger $audit): JsonResponse
    {
        $rules = [];
        foreach (self::LIMITS as $key => [$min, $max]) {
            $rules[$key] = ['sometimes', 'integer', "min:{$min}", "max:{$max}"];
        }
        $params = array_map('intval', [...self::DEFAULTS, ...$request->validate($rules)]);
        if (LoadTestRun::query()->whereIn('status', ['queued', 'running'])->exists()) {
            throw new ApiException(409, 'load_test_running', 'يوجد اختبار حمل قيد التشغيل. انتظر حتى ينتهي.');
        }

        try {
            $run = DB::transaction(fn (): LoadTestRun => LoadTestRun::query()->create(['params' => $params, 'started_by' => $request->user()?->getAuthIdentifier()]));
        } catch (UniqueConstraintViolationException) {
            throw new ApiException(409, 'load_test_running', 'يوجد اختبار حمل قيد التشغيل. انتظر حتى ينتهي.');
        }
        $audit->record('loadtest.started', $request->user(), $run, $params);
        RunLoadTest::dispatch($run->id);

        return response()->json(['data' => self::row($run->refresh())], 202);
    }

    public function show(string $id): JsonResponse
    {
        $run = LoadTestRun::query()->findOrFail($id);

        return response()->json(['data' => [...self::row($run), 'output' => $run->output]]);
    }

    /** @return array<string, mixed> */
    private static function row(LoadTestRun $r): array
    {
        return [
            'id' => $r->id, 'status' => $r->status, 'params' => $r->params, 'summary' => $r->summary, 'checks' => $r->checks ?? [],
            'passed' => $r->passed, 'error' => $r->error, 'created_at' => $r->created_at->toIso8601ZuluString(),
            'started_at' => $r->started_at?->toIso8601ZuluString(), 'finished_at' => $r->finished_at?->toIso8601ZuluString(),
        ];
    }
}
