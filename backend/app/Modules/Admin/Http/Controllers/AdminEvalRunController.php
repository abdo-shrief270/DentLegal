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
use Illuminate\Validation\Rule;

/**
 * «التقييم الآلي»: eval runs from the dashboard (PROJECT1_PLAN.md §5.14). A run is one synthetic dataset (or the
 * admins' eval questions, `feedback`) through one route; `consult` and `case` call Claude and need a cost cap the
 * admin approves, shown next to an estimate. One run at a time; results are kept for comparing two runs.
 */
final class AdminEvalRunController
{
    /** The admins' eval questions run as a consultant set. */
    private const FEEDBACK = 'feedback';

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
        if (EvalRun::query()->whereIn('status', ['queued', 'running'])->exists()) {
            throw new ApiException(409, 'eval_running', 'يوجد تقييم قيد التشغيل. انتظر حتى ينتهي.');
        }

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
            'id' => $r->id, 'dataset' => $r->dataset, 'route' => $r->route, 'model' => $r->model, 'effort' => $r->effort,
            'status' => $r->status, 'items_total' => $r->items_total, 'items_done' => $r->items_done, 'passed' => $r->passed, 'skipped' => $r->skipped,
            'cost_usd' => round((float) $r->cost_usd, 4), 'estimated_cost_usd' => $r->estimated_cost_usd !== null ? (float) $r->estimated_cost_usd : null,
            'max_cost_usd' => $r->max_cost_usd !== null ? (float) $r->max_cost_usd : null, 'verified' => $r->verified,
            'metrics' => $r->summary['metrics'] ?? null, 'error' => $r->error,
            'created_at' => $r->created_at->toIso8601ZuluString(), 'started_at' => $r->started_at?->toIso8601ZuluString(),
            'finished_at' => $r->finished_at?->toIso8601ZuluString(),
        ];
    }
}
