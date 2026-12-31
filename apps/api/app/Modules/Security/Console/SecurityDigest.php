<?php

declare(strict_types=1);

namespace App\Modules\Security\Console;

use App\Modules\Security\Models\SecurityEvent;
use App\Modules\Security\SecurityAccess;
use App\Modules\Security\SecurityEventType;
use App\Modules\Security\Severity;
use Illuminate\Console\Command;
use Illuminate\Support\Carbon;
use Illuminate\Support\Collection;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\Mail;

/**
 * Daily security digest, sent next to the AI health digest with the same mail plumbing: the last 24 hours of security
 * events by severity and type, and the high and medium ones listed. To the active admins and the configured extra
 * recipients (SecurityAccess). Counts, kinds and times only: no IP addresses, e-mails or phone numbers.
 */
final class SecurityDigest extends Command
{
    protected $signature = 'security:digest {--hours=24 : window ending now}';

    protected $description = 'Email the daily security digest (security events of the last 24 hours)';

    private const LISTED = 20;

    public function handle(): int
    {
        $to = now();
        $from = $to->copy()->subHours(max(1, (int) $this->option('hours')));
        /** @var Collection<int, SecurityEvent> $events */
        $events = SecurityEvent::query()->whereBetween('created_at', [$from, $to])->orderByDesc('created_at')->get();
        $high = $events->where('severity', Severity::High)->count();

        $subject = match (true) {
            $events->isEmpty() => 'DentLegal: ملخص الأمان اليومي — لا أحداث',
            $high > 0 => "DentLegal: ملخص الأمان اليومي — {$high} أحداث عالية الخطورة",
            default => 'DentLegal: ملخص الأمان اليومي — '.$events->count().' أحداث',
        };
        $body = $this->body($from, $to, $events);
        $recipients = SecurityAccess::digestRecipients();
        if ($recipients !== []) {
            Mail::raw($body, fn ($mail) => $mail->to($recipients)->subject($subject));
        }
        Log::info('security.digest', ['events' => $events->count(), 'high' => $high, 'recipients' => count($recipients)]);
        $this->line($body);

        return self::SUCCESS;
    }

    /** @param Collection<int, SecurityEvent> $events */
    private function body(Carbon $from, Carbon $to, Collection $events): string
    {
        $tz = 'Asia/Riyadh';
        $lines = [
            'ملخص الأمان اليومي في DentLegal',
            sprintf('الفترة: %s إلى %s (توقيت الرياض)', $from->copy()->tz($tz)->format('Y-m-d H:i'), $to->copy()->tz($tz)->format('Y-m-d H:i')),
            '',
        ];
        if ($events->isEmpty()) {
            $lines[] = 'لا توجد أحداث أمنية مسجلة في هذه الفترة.';
        } else {
            $lines[] = sprintf('الأحداث: %d · عالية: %d · متوسطة: %d · منخفضة: %d', $events->count(),
                $events->where('severity', Severity::High)->count(), $events->where('severity', Severity::Medium)->count(), $events->where('severity', Severity::Low)->count());
            $lines[] = '';
            $lines[] = 'حسب النوع:';
            foreach ($events->groupBy(fn (SecurityEvent $e): string => $e->type->value) as $type => $group) {
                $lines[] = '- '.SecurityEventType::from((string) $type)->label().': '.$group->count();
            }
            $important = $events->filter(fn (SecurityEvent $e): bool => $e->severity !== Severity::Low)->take(self::LISTED);
            if ($important->isNotEmpty()) {
                $lines[] = '';
                $lines[] = 'الأحداث العالية والمتوسطة (الأحدث أولًا):';
                foreach ($important as $e) {
                    $lines[] = sprintf('- %s · %s · %s', $e->created_at->copy()->tz($tz)->format('m-d H:i'), $e->severity->label(), $e->type->label());
                }
            }
        }
        $lines[] = '';
        $lines[] = 'التفاصيل والتصفية في بوابة الإدارة: «الأمان والمراقبة». ما يجب فعله لكل نوع: docs/runbook.md.';

        return implode("\n", $lines);
    }
}
