<?php

declare(strict_types=1);

namespace App\Modules\Admin\Http\Controllers;

use App\Modules\Admin\Jobs\RunEval;
use App\Modules\Admin\Models\EvalCandidate;
use App\Modules\Admin\Models\EvalRun;
use App\Modules\Admin\Support\EvalCostEstimate;
use App\Modules\Admin\Support\SpendLimit;
use App\Modules\Ai\AiService;
use App\Modules\Ai\AiServiceException;
use App\Modules\Ai\AiSettings;
use App\Modules\Audit\AuditLogger;
use App\Support\Api\ApiException;
use Illuminate\Database\UniqueConstraintViolationException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Validation\Rule;

/**
 * «التقييم الآلي»: eval runs from the dashboard (PROJECT1_PLAN.md §5.14). A run is one synthetic dataset (or the
 * admins' eval questions, `feedback`) through one route; `consult` and `case` call Claude and need a cost cap the
 * admin approves, shown next to an estimate. One run at a time; several model/effort settings can be started together as
 * a batch that runs them one after another. Results are kept for comparing runs.
 */
final class AdminEvalRunController
{
    /** The admins' eval questions run as a consultant set. */
    private const FEEDBACK = 'feedback';

    /** Settings per batch, and runs per comparison. */
    private const MAX_BATCH = 6;

    public function __construct(private readonly AiService $ai) {}

    public function index(): JsonResponse
    {
        try {
            $catalog = $this->ai->evalSets();
            $unavailable = false;
        } catch (AiServiceException) {
            $catalog = ['sets' => [], 'targets' => [], 'tolerance' => 0.02];
            $unavailable = true;
        }
        $sets = $catalog['sets'];
        $feedback = EvalCandidate::query()->count();
        if ($feedback > 0) {
            $sets[] = ['name' => self::FEEDBACK, 'kind' => 'consult', 'verified' => false, 'items' => $feedback, 'routes' => ['retrieve', 'consult']];
        }
        $models = [];
        foreach ((array) config('dentlegal.ai.models') as $id => $m) {
            $models[] = ['id' => $id, 'label' => $m['label'] ?? $id];
        }

        return response()->json(['data' => [
            'runs' => EvalRun::query()->latest()->limit(50)->get()->map(self::row(...)),
            'sets' => $sets,
            'targets' => $catalog['targets'],
            'tolerance' => $catalog['tolerance'],
            'ai_unavailable' => $unavailable,
            'models' => $models,
            'efforts' => config('dentlegal.ai.efforts'),
            // What the live app uses, the default choice for a run.
            'defaults' => ['consult' => AiSettings::for('consult'), 'case' => AiSettings::for('case_analysis')],
            'spend' => SpendLimit::status(),
        ]]);
    }

    public function estimate(Request $request): JsonResponse
    {
        $data = $request->validate([
            'route' => ['required', Rule::in(EvalRun::PAID_ROUTES)],
            'model' => ['required', Rule::in(array_keys((array) config('dentlegal.ai.models')))],
            'items' => ['required', 'integer', 'min:1', 'max:500'],
        ]);

        return response()->json(['data' => EvalCostEstimate::for($data['route'], $data['model'], (int) $data['items'])]);
    }

    public function store(Request $request, AuditLogger $audit): JsonResponse
    {
        $data = $request->validate([
            'dataset' => ['required', 'string', 'max:60', 'regex:/^[a-z0-9_]+$/'],
            'route' => ['required', Rule::in(['retrieve', 'consult', 'case', 'pii'])],
            'limit' => ['nullable', 'integer', 'min:1', 'max:500'],
            'model' => ['nullable', Rule::requiredIf(fn () => in_array($request->input('route'), EvalRun::PAID_ROUTES, true)), Rule::in(array_keys((array) config('dentlegal.ai.models')))],
            'effort' => ['nullable', Rule::requiredIf(fn () => in_array($request->input('route'), EvalRun::PAID_ROUTES, true)), Rule::in((array) config('dentlegal.ai.efforts'))],
            'max_cost_usd' => ['nullable', Rule::requiredIf(fn () => in_array($request->input('route'), EvalRun::PAID_ROUTES, true)), 'numeric', 'min:0.01', 'max:200'],
        ]);
        $set = $this->set($data['dataset']);
        if (! in_array($data['route'], $set['routes'], true)) {
            throw new ApiException(422, 'eval_route_mismatch', 'هذا المسار لا يناسب مجموعة الأسئلة المختارة.');
        }
        $paid = in_array($data['route'], EvalRun::PAID_ROUTES, true);
        $items = min($set['items'], (int) ($data['limit'] ?? $set['items']));
        self::ensureIdle();

        try {
            // A savepoint, so a lost race on the one-active-run index fails this insert alone.
            $run = DB::transaction(fn (): EvalRun => EvalRun::query()->create([
                'dataset' => $data['dataset'], 'route' => $data['route'], 'item_limit' => $data['limit'] ?? null, 'items_total' => $items,
                'model' => $paid ? $data['model'] : null, 'effort' => $paid ? $data['effort'] : null,
                'max_cost_usd' => $paid ? round((float) $data['max_cost_usd'], 2) : null,
                'estimated_cost_usd' => $paid ? EvalCostEstimate::for($data['route'], (string) $data['model'], $items)['estimated_cost_usd'] : null,
                'verified' => $set['verified'], 'started_by' => $request->user()?->getAuthIdentifier(),
            ]));
        } catch (UniqueConstraintViolationException) {
            throw new ApiException(409, 'eval_running', 'يوجد تقييم قيد التشغيل. انتظر حتى ينتهي.');
        }
        $audit->record('eval.run_started', $request->user(), $run, ['dataset' => $run->dataset, 'route' => $run->route, 'model' => $run->model, 'max_cost_usd' => $run->max_cost_usd]);
        RunEval::dispatch($run->id);

        return response()->json(['data' => self::row($run->refresh())], 202);
    }

    /** Several model/effort settings over the same questions: one run each, run one after another. */
    public function storeBatch(Request $request, AuditLogger $audit): JsonResponse
    {
        $models = array_keys((array) config('dentlegal.ai.models'));
        $data = $request->validate([
            'dataset' => ['required', 'string', 'max:60', 'regex:/^[a-z0-9_]+$/'],
            'route' => ['required', Rule::in(EvalRun::PAID_ROUTES)],
            'limit' => ['nullable', 'integer', 'min:1', 'max:500'],
            'configs' => ['required', 'array', 'min:2', 'max:'.self::MAX_BATCH],
            'configs.*.model' => ['required', Rule::in($models)],
            'configs.*.effort' => ['required', Rule::in((array) config('dentlegal.ai.efforts'))],
            'configs.*.max_cost_usd' => ['required', 'numeric', 'min:0.01', 'max:200'],
        ]);
        $keys = array_map(fn (array $c): string => $c['model'].'|'.$c['effort'], $data['configs']);
        if (count(array_unique($keys)) !== count($keys)) {
            throw new ApiException(422, 'eval_duplicate_config', 'كل إعداد (نموذج + effort) يُختار مرة واحدة.');
        }
        $set = $this->set($data['dataset']);
        if (! in_array($data['route'], $set['routes'], true)) {
            throw new ApiException(422, 'eval_route_mismatch', 'هذا المسار لا يناسب مجموعة الأسئلة المختارة.');
        }
        $items = min($set['items'], (int) ($data['limit'] ?? $set['items']));
        self::ensureIdle();

        $batch = (string) Str::uuid();
        try {
            $runs = DB::transaction(function () use ($data, $set, $items, $batch, $request): array {
                $runs = [];
                foreach (array_values($data['configs']) as $i => $c) {
                    $runs[] = EvalRun::query()->create([
                        'batch_id' => $batch, 'batch_position' => $i + 1, 'status' => $i === 0 ? 'queued' : 'waiting',
                        'dataset' => $data['dataset'], 'route' => $data['route'], 'item_limit' => $data['limit'] ?? null, 'items_total' => $items,
                        'model' => $c['model'], 'effort' => $c['effort'], 'max_cost_usd' => round((float) $c['max_cost_usd'], 2),
                        'estimated_cost_usd' => EvalCostEstimate::for($data['route'], (string) $c['model'], $items)['estimated_cost_usd'],
                        'verified' => $set['verified'], 'started_by' => $request->user()?->getAuthIdentifier(),
                    ]);
                }

                return $runs;
            });
        } catch (UniqueConstraintViolationException) {
            throw new ApiException(409, 'eval_running', 'يوجد تقييم قيد التشغيل. انتظر حتى ينتهي.');
        }
        $audit->record('eval.batch_started', $request->user(), $runs[0], [
            'dataset' => $data['dataset'], 'route' => $data['route'], 'batch_id' => $batch,
            'configs' => array_map(fn (EvalRun $r): array => ['model' => $r->model, 'effort' => $r->effort, 'max_cost_usd' => $r->max_cost_usd], $runs),
            'max_cost_usd' => round(array_sum(array_map(fn (EvalRun $r): float => (float) $r->max_cost_usd, $runs)), 2),
        ]);
        RunEval::dispatch($runs[0]->id);

        return response()->json(['data' => array_map(fn (EvalRun $r): array => self::row($r->refresh()), $runs)], 202);
    }

    /** Cancels a batch's runs that haven't started; the one running finishes. */
    public function cancelBatch(Request $request, string $batch, AuditLogger $audit): JsonResponse
    {
        $runs = EvalRun::query()->where('batch_id', $batch)->orderBy('batch_position')->get();
        if ($runs->isEmpty()) {
            throw new ApiException(404, 'not_found', 'لم يُعثر على الدفعة.');
        }
        $canceled = EvalRun::query()->where('batch_id', $batch)->where('status', 'waiting')
            ->update(['status' => 'canceled', 'finished_at' => now(), 'error' => 'canceled']);
        if ($canceled > 0) {
            $audit->record('eval.batch_canceled', $request->user(), $runs->first(), ['batch_id' => $batch, 'canceled' => $canceled]);
        }

        return response()->json(['data' => ['canceled' => $canceled]]);
    }

    /**
     * Two to six finished runs of the same set and route in one table. The first id is the baseline; each other run
     * is judged against it the same way as a two-run comparison (ai-svc /v1/eval/compare).
     */
    public function compareMany(Request $request): JsonResponse
    {
        $data = $request->validate([
            'ids' => ['required', 'array', 'min:2', 'max:'.self::MAX_BATCH],
            'ids.*' => ['required', 'uuid', 'distinct'],
        ]);
        $found = EvalRun::query()->where('status', 'succeeded')->whereIn('id', $data['ids'])->get()->keyBy('id');
        $runs = array_map(fn (string $id): EvalRun => $found[$id] ?? throw new ApiException(404, 'not_found', 'اختر تشغيلات مكتملة.'), $data['ids']);
        $base = $runs[0];
        foreach ($runs as $r) {
            if ($r->dataset !== $base->dataset || $r->route !== $base->route) {
                throw new ApiException(422, 'eval_not_comparable', 'لا تُقارن إلا نتائج المجموعة نفسها والمسار نفسه.');
            }
        }

        $metrics = [];
        $verdicts = [];
        foreach (array_slice($runs, 1) as $i => $other) {
            try {
                $table = $this->ai->compareEvals((array) $base->summary, (array) $other->summary);
            } catch (AiServiceException) {
                throw new ApiException(503, 'ai_unavailable', 'خدمة الذكاء الاصطناعي غير متاحة الآن. حاول بعد قليل.');
            }
            $col = $i + 1;
            foreach ((array) ($table['rows'] ?? []) as $row) {
                $name = (string) $row['metric'];
                $metrics[$name] ??= [
                    'metric' => $name, 'target' => $row['target'] ?? null, 'higher_is_better' => $row['higher_is_better'] ?? null,
                    'judged' => (bool) ($row['judged'] ?? false), 'values' => array_fill(0, count($runs), null), 'worse' => array_fill(0, count($runs), false),
                ];
                $metrics[$name]['values'][0] ??= $row['a'] ?? null;
                $metrics[$name]['values'][$col] = $row['b'] ?? null;
                $metrics[$name]['worse'][$col] = (bool) ($row['worse'] ?? false);
            }
            $verdicts[] = ['id' => $other->id, 'regressions' => array_values((array) ($table['regressions'] ?? [])),
                'is_worse' => (bool) ($table['b_is_worse'] ?? false), 'cost_ratio' => $table['cost_ratio'] ?? null];
        }

        return response()->json(['data' => [
            'runs' => array_map(self::row(...), $runs), 'metrics' => array_values($metrics), 'verdicts' => $verdicts,
        ]]);
    }

    public function show(string $id): JsonResponse
    {
        $run = EvalRun::query()->findOrFail($id);

        return response()->json(['data' => [...self::row($run), 'items' => $run->items ?? [], 'notes' => $run->notes ?? [], 'report' => $run->report]]);
    }

    public function compare(Request $request): JsonResponse
    {
        $data = $request->validate(['a' => ['required', 'uuid'], 'b' => ['required', 'uuid', 'different:a']]);
        $a = EvalRun::query()->where('status', 'succeeded')->findOrFail($data['a']);
        $b = EvalRun::query()->where('status', 'succeeded')->findOrFail($data['b']);
        if ($a->dataset !== $b->dataset || $a->route !== $b->route) {
            throw new ApiException(422, 'eval_not_comparable', 'لا تُقارن إلا نتائج المجموعة نفسها والمسار نفسه.');
        }

        try {
            $table = $this->ai->compareEvals((array) $a->summary, (array) $b->summary);
        } catch (AiServiceException $e) {
            throw new ApiException(503, 'ai_unavailable', 'خدمة الذكاء الاصطناعي غير متاحة الآن. حاول بعد قليل.');
        }

        return response()->json(['data' => ['a' => self::row($a), 'b' => self::row($b), ...$table]]);
    }

    private static function ensureIdle(): void
    {
        if (EvalRun::query()->whereIn('status', EvalRun::BUSY)->exists()) {
            throw new ApiException(409, 'eval_running', 'يوجد تقييم قيد التشغيل. انتظر حتى ينتهي.');
        }
    }

    /** @return array{name: string, kind: string, verified: bool, items: int, routes: list<string>} */
    private function set(string $name): array
    {
        if ($name === self::FEEDBACK) {
            $n = EvalCandidate::query()->count();
            if ($n === 0) {
                throw new ApiException(422, 'eval_set_empty', 'لا توجد أسئلة تقييم بعد. أضفها من صفحة «أسئلة التقييم».');
            }

            return ['name' => $name, 'kind' => 'consult', 'verified' => false, 'items' => $n, 'routes' => ['retrieve', 'consult']];
        }
        try {
            $sets = $this->ai->evalSets()['sets'];
        } catch (AiServiceException) {
            throw new ApiException(503, 'ai_unavailable', 'خدمة الذكاء الاصطناعي غير متاحة الآن. حاول بعد قليل.');
        }
        foreach ($sets as $set) {
            if ($set['name'] === $name) {
                return $set;
            }
        }
        throw new ApiException(422, 'eval_set_not_found', 'مجموعة الأسئلة غير موجودة.');
    }

    /** @return array<string, mixed> */
    private static function row(EvalRun $r): array
    {
        return [
            'id' => $r->id, 'batch_id' => $r->batch_id, 'batch_position' => $r->batch_position, 'dataset' => $r->dataset, 'route' => $r->route, 'model' => $r->model, 'effort' => $r->effort,
            'status' => $r->status, 'items_total' => $r->items_total, 'items_done' => $r->items_done, 'passed' => $r->passed, 'skipped' => $r->skipped,
            'cost_usd' => round((float) $r->cost_usd, 4), 'estimated_cost_usd' => $r->estimated_cost_usd !== null ? (float) $r->estimated_cost_usd : null,
            'max_cost_usd' => $r->max_cost_usd !== null ? (float) $r->max_cost_usd : null, 'verified' => $r->verified,
            'metrics' => $r->summary['metrics'] ?? null, 'error' => $r->error,
            'created_at' => $r->created_at->toIso8601ZuluString(), 'started_at' => $r->started_at?->toIso8601ZuluString(),
            'finished_at' => $r->finished_at?->toIso8601ZuluString(),
        ];
    }
}
