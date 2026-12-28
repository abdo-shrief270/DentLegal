<?php

declare(strict_types=1);

namespace App\Modules\Security;

use App\Modules\Security\Jobs\SendSecurityAlert;
use App\Modules\Security\Models\SecurityEvent;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\Log;
use Illuminate\Support\Facades\RateLimiter;

/**
 * Records `security_events` (docs/runbook.md «تنبيهات الأمان»). Single failures stay in the audit log; this turns
 * repeated ones into one event when a threshold is reached inside the window (config dentlegal.security), and raises
 * the real-time webhook for high severity, at most once per event type per throttle period (the next message says
 * how many were held back). Details hold counts, kinds and ids only: never codes, passwords, phone numbers or emails.
 */
final class SecurityMonitor
{
    /**
     * @param  array<string, mixed>  $details
     * @param  string|false|null  $ip  the client address; null takes the current request's, false stores none (console)
     */
    public function record(SecurityEventType $type, ?Severity $severity = null, ?string $userId = null, array $details = [], string|false|null $ip = null): SecurityEvent
    {
        $severity ??= $type->defaultSeverity();
        $event = SecurityEvent::query()->create([
            'type' => $type,
            'severity' => $severity,
            'user_id' => $userId,
            'ip' => $ip === false ? null : ($ip ?? request()->ip()),
            'details' => $details,
            'created_at' => now(),
        ]);
        Log::warning('security.event', ['type' => $type->value, 'severity' => $severity->value, 'event_id' => $event->id]);
        if ($severity === Severity::High) {
            $this->alert($event);
        }

        return $event;
    }

    /** A failed sign-in (app or portal). Per IP: an event when the threshold is reached in the window. */
    public function loginFailed(string $surface): void
    {
        $ip = (string) request()->ip();
        $count = $this->hit('login_ip:'.$ip, (int) config('dentlegal.security.failed_logins_per_ip'));
        if ($count !== null) {
            $this->record(SecurityEventType::LoginFailuresIp, null, null, ['surface' => $surface, 'failures' => $count, 'window_minutes' => self::window()]);
        }
    }

    /** A wrong two-factor code from a user who already gave the right password. */
    public function twoFactorFailed(string $userId): void
    {
        $count = $this->hit('2fa:'.$userId, (int) config('dentlegal.security.two_factor_failures'));
        if ($count !== null) {
            $this->record(SecurityEventType::TwoFactorFailures, null, $userId, ['failures' => $count, 'window_minutes' => self::window()]);
        }
    }

    /**
     * A wrong one-time code: `activation` (dentist activation / password reset), `staff_activation`, `otp`, `app_lock`.
     * Counted per target (a hashed phone number or an account id, when known) and per IP.
     */
    public function codeFailed(string $kind, ?string $target = null, ?string $userId = null, bool $countIp = true): void
    {
        $threshold = (int) config('dentlegal.security.code_failures');
        if ($target !== null && ($count = $this->hit("code:{$kind}:".hash('sha256', $target), $threshold)) !== null) {
            $this->record(SecurityEventType::CodeBruteForce, null, $userId, ['kind' => $kind, 'scope' => 'account', 'failures' => $count, 'window_minutes' => self::window()]);
        }
        if ($countIp && ($count = $this->hit('code_ip:'.request()->ip(), $threshold)) !== null) {
            $this->record(SecurityEventType::CodeBruteForce, null, null, ['kind' => $kind, 'scope' => 'ip', 'failures' => $count, 'window_minutes' => self::window()]);
        }
    }

    /** A 401 or 403 answer, per signed-in user or else per IP. */
    public function accessDenied(int $status, ?string $userId, string $code): void
    {
        $actor = $userId !== null ? 'user:'.$userId : 'ip:'.request()->ip();
        $count = $this->hit('denied:'.$actor, (int) config('dentlegal.security.denials_per_actor'));
        if ($count !== null) {
            $this->record(SecurityEventType::AccessDeniedBurst, null, $userId, ['denials' => $count, 'last_status' => $status, 'last_code' => $code, 'window_minutes' => self::window()]);
        }
    }

    /**
     * Counts one more in the bucket's window; returns the count when it has just reached the threshold (once per
     * window), null otherwise.
     */
    private function hit(string $bucket, int $threshold): ?int
    {
        $count = RateLimiter::hit('security:'.$bucket, self::window() * 60);

        return $threshold > 0 && $count === $threshold ? $count : null;
    }

    private static function window(): int
    {
        return max(1, (int) config('dentlegal.security.window_minutes'));
    }

    private function alert(SecurityEvent $event): void
    {
        $key = 'security_alert:'.$event->type->value;
        if (! Cache::add($key, true, now()->addMinutes(max(1, (int) config('dentlegal.security.alert_throttle_minutes'))))) {
            Cache::increment($key.':held');

            return;
        }
        $held = (int) Cache::pull($key.':held', 0);
        SendSecurityAlert::dispatch(self::alertText($event, $held));
    }

    public static function alertText(SecurityEvent $event, int $held = 0): string
    {
        $facts = collect($event->details)
            ->only(['surface', 'kind', 'scope', 'failures', 'denials', 'window_minutes', 'level', 'lock_minutes', 'credits', 'period', 'action', 'role', 'from', 'to'])
            ->map(fn ($v, $k): string => "{$k}: ".(is_scalar($v) ? (string) $v : json_encode($v)))
            ->implode(' · ');

        return implode("\n", array_filter([
            "DentLegal — تنبيه أمني ({$event->severity->label()}): {$event->type->label()}",
            $facts !== '' ? $facts : null,
            $held > 0 ? "و{$held} أحداث مماثلة أخرى لم تُرسل خلال فترة التهدئة." : null,
            'التفاصيل في بوابة الإدارة: «الأمان والمراقبة».',
        ]));
    }
}
