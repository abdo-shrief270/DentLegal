<?php

declare(strict_types=1);

namespace App\Modules\Admin\Http\Controllers;

use App\Modules\Admin\Support\AiCosts;
use App\Modules\Admin\Support\AppSettings;
use App\Modules\Admin\Support\ReviewTimes;
use App\Modules\Admin\Support\SpendLimit;
use App\Modules\Audit\AuditLogger;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/** «تكاليف الذكاء الاصطناعي», the daily spend limit and «زمن المراجعة». */
final class AdminInsightsController
{
    public function costs(Request $request, AiCosts $costs): JsonResponse
    {
        return response()->json(['data' => $costs->report((string) $request->query('range', '30d'))]);
    }

    public function reviewTimes(Request $request, ReviewTimes $times): JsonResponse
    {
        return response()->json(['data' => $times->report((string) $request->query('range', '30d'))]);
    }

    public function spendLimit(): JsonResponse
    {
        return response()->json(['data' => SpendLimit::status()]);
    }

    public function updateSpendLimit(Request $request, AuditLogger $audit): JsonResponse
    {
        $data = $request->validate(['daily_limit_usd' => ['required', 'numeric', 'min:1', 'max:10000']]);
        $before = SpendLimit::limitUsd();
        AppSettings::set(SpendLimit::KEY, round((float) $data['daily_limit_usd'], 2), $request->user()?->getAuthIdentifier());
        $audit->record('ai.spend_limit_updated', $request->user(), null, ['before' => $before, 'after' => SpendLimit::limitUsd()]);

        return response()->json(['data' => SpendLimit::status()]);
    }
}
