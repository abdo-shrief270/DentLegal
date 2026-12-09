<?php

declare(strict_types=1);

namespace App\Modules\Admin\Console;

use App\Modules\Admin\Support\SpendLimit;
use Illuminate\Console\Command;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;

/**
 * Every 15 minutes: today's Claude spend (Riyadh day) against the admin's daily limit. At 80% and at 100% it emails
 * AI_HEALTH_RECIPIENTS (and posts to ALERT_WEBHOOK_URL), once per threshold per day. Amounts only, no content.
 */
final class AiSpendAlert extends Command
{
    protected $signature = 'ai:spend-alert';

    protected $description = 'Alert the admins when today\'s AI spend passes 80% or 100% of the daily limit';

    public function handle(): int
    {
        $limit = SpendLimit::limitUsd();
        $today = SpendLimit::todayUsd();
        if ($limit <= 0) {
            return self::SUCCESS;
        }
        $level = match (true) {
            $today >= $limit => 'over',
            $today >= $limit * SpendLimit::WARN_AT => 'warn',
            default => null,
        };
        if ($level === null) {
            return self::SUCCESS;
        }
        $day = now('Asia/Riyadh')->toDateString();
        // add() only succeeds once per key: one alert per threshold per day, even with overlapping runs.
        if (! Cache::add("ai_spend_alert:{$day}:{$level}", true, now()->addDays(2))) {
            return self::SUCCESS;
        }

        $subject = $level === 'over'
            ? sprintf('DentLegal: تجاوز إنفاق الذكاء الاصطناعي اليوم الحد ($%.2f من $%.2f)', $today, $limit)
            : sprintf('DentLegal: إنفاق الذكاء الاصطناعي اليوم بلغ %d%% من الحد ($%.2f من $%.2f)', (int) round($today / $limit * 100), $today, $limit);
        $body = implode("\n", [
            $subject,
            '',
            'الحد اليومي للتنبيه وليس للإيقاف: طلبات الأطباء محدودة برصيد نقاطهم.',
            'التفاصيل في بوابة الإدارة: «تكاليف الذكاء الاصطناعي»، ويمكن تعديل الحد من «نماذج الذكاء الاصطناعي».',
        ]);
        $recipients = (array) config('dentlegal.ai_health.recipients');
        if ($recipients !== []) {
            Mail::raw($body, fn ($mail) => $mail->to($recipients)->subject($subject));
        }
        if (filled(config('dentlegal.ai_health.webhook_url'))) {
            Http::timeout(10)->post((string) config('dentlegal.ai_health.webhook_url'), ['text' => $subject]);
        }
        Log::warning('ai.spend_alert', ['level' => $level, 'today_usd' => $today, 'limit_usd' => $limit]);
        $this->line($subject);

        return self::SUCCESS;
    }
}
