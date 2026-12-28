<?php

declare(strict_types=1);

namespace App\Modules\Security;

use App\Support\Api\ApiException;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\RateLimiter;

/**
 * Per-account sign-in lock-out with exponential backoff (docs/runbook.md «تنبيهات الأمان»). The route limits are per
 * IP (or e-mail + IP) and a minute long; this one follows the account whatever the address: after
 * `failed_logins_per_account` wrong passwords (or two-factor codes) within the window, sign-in for that login is
 * closed for `lock_base_minutes`, then twice as long on each further lock within `lock_reset_hours`, up to
 * `lock_max_minutes`. A lock ends on its own; a successful sign-in resets the count and the backoff.
 *
 * The key is the login as typed and normalised (phone or e-mail), hashed, so unknown accounts lock exactly like real
 * ones and the answer says nothing about which accounts exist.
 */
final class AccountLockout
{
    public function __construct(private readonly SecurityMonitor $monitor) {}

    /** Throws 429 `account_locked` (with Retry-After) while the account is locked. */
    public function ensureNotLocked(string $account): void
    {
        $seconds = $this->lockedFor($account);
        if ($seconds > 0) {
            throw self::lockedException($seconds);
        }
    }

    /** Seconds left on the account's lock, 0 when it isn't locked. */
    public function lockedFor(string $account): int
    {
        $until = (int) Cache::get(self::key($account, 'until'), 0);

        return max(0, $until - now()->getTimestamp());
    }

    /**
     * One more failure; returns the lock length in seconds when this failure locked the account, null otherwise.
     *
     * @param  string  $surface  `app` (dentist and clinic sign-in) or `portal` (lawyers and admins)
     */
    public function failed(string $account, string $surface, ?string $userId = null): ?int
    {
        $c = (array) config('dentlegal.security');
        $fails = RateLimiter::hit(self::key($account, 'fails'), max(1, (int) $c['window_minutes']) * 60);
        if ($fails < max(1, (int) $c['failed_logins_per_account'])) {
            return null;
        }
        RateLimiter::clear(self::key($account, 'fails'));
        $level = (int) Cache::get(self::key($account, 'level'), 0) + 1;
        Cache::put(self::key($account, 'level'), $level, now()->addHours(max(1, (int) $c['lock_reset_hours'])));
        $minutes = (int) min((int) $c['lock_base_minutes'] * 2 ** ($level - 1), (int) $c['lock_max_minutes']);
        $until = now()->addMinutes($minutes);
        Cache::put(self::key($account, 'until'), $until->getTimestamp(), $until);

        $this->monitor->record(
            SecurityEventType::AccountLocked,
            $level >= 3 ? Severity::High : Severity::Medium,
            $userId,
            ['surface' => $surface, 'failures' => $fails, 'level' => $level, 'lock_minutes' => $minutes, 'known_account' => $userId !== null],
        );

        return $minutes * 60;
    }

    public function succeeded(string $account): void
    {
        RateLimiter::clear(self::key($account, 'fails'));
        Cache::forget(self::key($account, 'level'));
        Cache::forget(self::key($account, 'until'));
    }

    public static function lockedException(int $seconds): ApiException
    {
        $minutes = max(1, (int) ceil($seconds / 60));

        return new ApiException(
            429,
            'account_locked',
            "تم إيقاف تسجيل الدخول لهذا الحساب مؤقتًا بعد محاولات خاطئة متكررة. حاول مرة أخرى بعد {$minutes} دقيقة.",
            ['retry_after_s' => $seconds],
            ['Retry-After' => (string) $seconds],
        );
    }

    private static function key(string $account, string $part): string
    {
        return 'lockout:'.hash('sha256', mb_strtolower(trim($account))).':'.$part;
    }
}
