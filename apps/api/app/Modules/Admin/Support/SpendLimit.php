<?php

declare(strict_types=1);

namespace App\Modules\Admin\Support;

use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

/**
 * The daily Claude spend limit (Riyadh day). Admins change it on «تكاليف الذكاء الاصطناعي»; until then it is
 * AI_DAILY_COST_ALERT_USD. Crossing 80% and 100% each sends one alert a day (ai:spend-alert). It alerts only:
 * dentists' requests are capped by their credits, not stopped by this limit.
 */
final class SpendLimit
{
    public const KEY = 'daily_spend_limit_usd';

    public const WARN_AT = 0.8;

    public static function limitUsd(): float
    {
        return (float) AppSettings::get(self::KEY, config('dentlegal.ai_health.daily_cost_max_usd'));
    }

    public static function dayStart(): Carbon
    {
        return now('Asia/Riyadh')->startOfDay()->utc();
    }

    public static function todayUsd(): float
    {
        return round((float) DB::table('ai_runs')->where('created_at', '>=', self::dayStart())->sum('cost_usd'), 4);
    }

    /** @return array<string, mixed> */
    public static function status(): array
    {
        $limit = self::limitUsd();
        $today = self::todayUsd();

        return [
            'daily_limit_usd' => $limit,
            'default_limit_usd' => (float) config('dentlegal.ai_health.daily_cost_max_usd'),
            'today_usd' => $today,
            'used_share' => $limit > 0 ? round($today / $limit, 3) : null,
            'recipients' => count((array) config('dentlegal.ai_health.recipients')),
            ...AppSettings::meta(self::KEY),
        ];
    }
}
