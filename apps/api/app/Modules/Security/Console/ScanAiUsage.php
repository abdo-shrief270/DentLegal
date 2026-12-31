<?php

declare(strict_types=1);

namespace App\Modules\Security\Console;

use App\Modules\Credits\Support\Credits;
use App\Modules\Security\SecurityEventType;
use App\Modules\Security\SecurityMonitor;
use App\Modules\Security\Severity;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;

/**
 * Every 15 minutes: users whose AI usage (credit_transactions of type usage, at real cost, waived or not) passed the
 * hourly or daily spike threshold. One event per user, period and day; twice the threshold is high severity.
 */
final class ScanAiUsage extends Command
{
    protected $signature = 'security:scan-ai-usage';

    protected $description = 'Record a security event for users with unusual AI usage';

    public function handle(SecurityMonitor $monitor): int
    {
        $found = 0;
        foreach (['hour' => [1, 'ai_spike_credits_hour'], 'day' => [24, 'ai_spike_credits_day']] as $period => [$hours, $setting]) {
            $threshold = (int) config("dentlegal.security.{$setting}");
            if ($threshold <= 0) {
                continue;
            }
            $rows = DB::table('credit_transactions')->where('type', 'usage')->where('created_at', '>=', now()->subHours($hours))
                ->groupBy('user_id')->havingRaw('coalesce(sum(cost_micros), 0) >= ?', [Credits::toMicros($threshold)])
                ->selectRaw('user_id, coalesce(sum(cost_micros), 0) as micros, count(*) as requests')->get();
            foreach ($rows as $row) {
                if (! Cache::add("security:ai_spike:{$row->user_id}:{$period}:".now('Asia/Riyadh')->toDateString(), true, now()->addDays(2))) {
                    continue;
                }
                $credits = Credits::fromMicros((int) $row->micros);
                $monitor->record(SecurityEventType::AiUsageSpike, $credits >= 2 * $threshold ? Severity::High : Severity::Medium, (string) $row->user_id,
                    ['period' => $period, 'credits' => $credits, 'threshold' => $threshold, 'requests' => (int) $row->requests], false);
                $found++;
            }
        }
        $this->line("ai usage spikes recorded: {$found}");

        return self::SUCCESS;
    }
}
