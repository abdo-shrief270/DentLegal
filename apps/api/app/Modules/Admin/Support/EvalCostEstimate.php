<?php

declare(strict_types=1);

namespace App\Modules\Admin\Support;

use App\Modules\Admin\Models\EvalRun;
use Illuminate\Support\Facades\DB;

/**
 * What an eval run that calls Claude will likely cost, shown before the admin approves it: per item from the last
 * finished run of the same route and model, else from live use of that model in the last 30 days, else the §5.14
 * cost target. The suggested cap is half as much again, so an ordinary run is not cut short.
 */
final class EvalCostEstimate
{
    /** §5.14 targets per item, used when nothing has run on this model yet. */
    private const TARGET_PER_ITEM = ['consult' => 0.05, 'case' => 0.50];

    private const LIVE_RUN_TYPE = ['consult' => 'consult', 'case' => 'case_analysis'];

    /** @return array{per_item_usd: float, basis: string, estimated_cost_usd: float, suggested_cap_usd: float} */
    public static function for(string $route, string $model, int $items): array
    {
        [$perItem, $basis] = self::perItem($route, $model);
        $estimate = round($perItem * $items, 2);

        return [
            'per_item_usd' => round($perItem, 4),
            'basis' => $basis,
            'estimated_cost_usd' => $estimate,
            'suggested_cap_usd' => min(200.0, max(0.5, ceil($estimate * 150) / 100)),
        ];
    }

    /** @return array{0: float, 1: string} */
    private static function perItem(string $route, string $model): array
    {
        $last = EvalRun::query()->where('status', 'succeeded')->where('route', $route)->where('model', $model)
            ->whereRaw('items_total > coalesce(skipped, 0)')->latest('finished_at')->first();
        if ($last !== null && (float) $last->cost_usd > 0) {
            return [(float) $last->cost_usd / ($last->items_total - (int) $last->skipped), 'last_eval'];
        }

        // One request is several ai_runs rows (a repair, the draft): cost per subject, not per row.
        $live = DB::table('ai_runs')->where('run_type', self::LIVE_RUN_TYPE[$route])->where('model_served', $model)
            ->whereNotNull('subject_id')->where('created_at', '>=', now()->subDays(30))
            ->selectRaw('sum(cost_usd) as cost, count(distinct subject_id) as n')->first();
        if ($live !== null && (int) $live->n >= 3) {
            return [(float) $live->cost / (int) $live->n, 'live_use'];
        }

        return [self::TARGET_PER_ITEM[$route], 'target'];
    }
}
