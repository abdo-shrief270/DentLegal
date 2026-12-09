<?php

declare(strict_types=1);

namespace App\Modules\Admin\Support;

use Illuminate\Database\Query\Builder;
use Illuminate\Support\Facades\DB;

/**
 * «تكاليف الذكاء الاصطناعي»: Claude spend from ai_runs by day (Riyadh), by use, by model and by dentist, with the
 * token mix that drives it (output and cache reads). Counts and amounts only.
 */
final class AiCosts
{
    public const RANGES = ['7d' => 7, '30d' => 30, '90d' => 90];

    /** @return array<string, mixed> */
    public function report(string $range): array
    {
        $days = self::RANGES[$range] ?? 30;
        $from = now('Asia/Riyadh')->startOfDay()->subDays($days - 1)->utc();
        $runs = fn (): Builder => DB::table('ai_runs')->where('ai_runs.created_at', '>=', $from);

        $t = $runs()->selectRaw(
            'count(*) as runs, coalesce(sum(cost_usd), 0) as cost, coalesce(sum(input_tokens), 0) as input,
             coalesce(sum(output_tokens), 0) as output, coalesce(sum(cache_read_tokens), 0) as cache_read,
             coalesce(sum(cache_write_tokens), 0) as cache_write'
        )->first();
        $prompt = (int) $t->input + (int) $t->cache_read + (int) $t->cache_write;

        $byDay = $runs()->selectRaw("to_char(created_at at time zone 'UTC' at time zone 'Asia/Riyadh', 'YYYY-MM-DD') as day, sum(cost_usd) as cost, count(*) as runs")
            ->groupBy('day')->pluck('cost', 'day');
        $series = [];
        for ($i = 0; $i < $days; $i++) {
            $day = now('Asia/Riyadh')->startOfDay()->subDays($days - 1 - $i)->toDateString();
            $series[] = ['day' => $day, 'cost_usd' => round((float) ($byDay[$day] ?? 0), 4)];
        }

        $group = fn (string $column): array => $runs()->selectRaw("coalesce({$column}, '—') as k, count(*) as runs, sum(cost_usd) as cost, sum(output_tokens) as output")
            ->groupBy('k')->orderByDesc('cost')->get()
            ->map(fn (object $r): array => [
                'key' => (string) $r->k, 'runs' => (int) $r->runs, 'cost_usd' => round((float) $r->cost, 4),
                'avg_cost_usd' => $r->runs > 0 ? round((float) $r->cost / (int) $r->runs, 4) : 0.0, 'output_tokens' => (int) $r->output,
            ])->all();

        $dentists = $runs()->join('users', 'users.id', '=', 'ai_runs.user_id')
            ->selectRaw('users.id, users.name, count(*) as runs, sum(ai_runs.cost_usd) as cost')
            ->groupBy('users.id', 'users.name')->orderByDesc('cost')->limit(10)->get()
            ->map(fn (object $r): array => ['id' => (string) $r->id, 'name' => (string) $r->name, 'runs' => (int) $r->runs, 'cost_usd' => round((float) $r->cost, 4)])->all();

        return [
            'range' => array_key_exists($range, self::RANGES) ? $range : '30d',
            'total_usd' => round((float) $t->cost, 4),
            'runs' => (int) $t->runs,
            'avg_per_day_usd' => round((float) $t->cost / $days, 4),
            'tokens' => ['input' => (int) $t->input, 'output' => (int) $t->output, 'cache_read' => (int) $t->cache_read, 'cache_write' => (int) $t->cache_write],
            // Share of prompt tokens read from the cache (≈ 10× cheaper than fresh input).
            'cache_hit_rate' => $prompt > 0 ? round((int) $t->cache_read / $prompt, 3) : null,
            'daily' => $series,
            'by_use' => $group('run_type'),
            'by_model' => $group('model_served'),
            'top_dentists' => $dentists,
            'spend_limit' => SpendLimit::status(),
        ];
    }
}
