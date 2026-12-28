<?php

declare(strict_types=1);

namespace App\Modules\Security;

use App\Modules\Audit\AuditLog;
use App\Modules\Identity\Models\User;

/**
 * A portal sign-in (lawyer or admin) from a device not seen before. No geo-IP: the device is the browser's user agent
 * with its version numbers removed (so a browser update is not a new device), compared with the user agents of the
 * user's earlier portal sign-ins already in the audit log. The very first sign-in is not reported.
 */
final class NewDeviceCheck
{
    private const LOOKBACK = 200;

    public function __construct(private readonly SecurityMonitor $monitor) {}

    public function check(User $user, string $userAgent): bool
    {
        $earlier = AuditLog::query()->where('actor_id', $user->id)->where('action', 'dashboard.login')
            ->orderByDesc('occurred_at')->limit(self::LOOKBACK)->pluck('user_agent');
        if ($earlier->isEmpty()) {
            return false;
        }
        $device = self::family($userAgent);
        if ($earlier->contains(fn (?string $ua): bool => self::family((string) $ua) === $device)) {
            return false;
        }
        $adminRole = $user->adminRole();
        $this->monitor->record(SecurityEventType::NewDevice, $adminRole !== null ? Severity::Medium : Severity::Low, $user->id, [
            'role' => $adminRole->value ?? 'lawyer',
            'device_hash' => substr(hash('sha256', $device), 0, 16),
            'device' => mb_substr($device, 0, 120),
        ]);

        return true;
    }

    /** "Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) … Chrome/131.0.0.0" → the same text without version numbers. */
    public static function family(string $userAgent): string
    {
        $ua = mb_strtolower(mb_substr($userAgent, 0, 255));
        $ua = (string) preg_replace('/[0-9][0-9._]*/', '', $ua);

        return trim((string) preg_replace('/\s+/', ' ', $ua));
    }
}
