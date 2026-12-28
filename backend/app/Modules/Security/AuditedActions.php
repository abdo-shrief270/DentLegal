<?php

declare(strict_types=1);

namespace App\Modules\Security;

use App\Modules\Audit\AuditLog;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\User;
use Throwable;

/**
 * Surfaces audit entries that matter for security (AuditLog `created`, registered in AppServiceProvider): code
 * failures feed the brute-force thresholds; admin-account, permission, AI-setting and publish actions become events of
 * their own. The audit entry stays the record; the event points back to it. A failure here is reported and swallowed:
 * it must never stop the audited action.
 */
final class AuditedActions
{
    private const CODE_FAILURES = [
        'auth.activation_failed' => 'activation',
        'dc.staff.activation_failed' => 'staff_activation',
        'auth.otp_failed' => 'otp',
        'dc.app_lock.password_failed' => 'app_lock',
    ];

    private const PUBLISHED = ['nda.published', 'knowledge.version_published', 'dc.template_published'];

    private const AI_SETTINGS = ['ai.settings_updated', 'ai.spend_limit_updated'];

    public function __construct(private readonly SecurityMonitor $monitor) {}

    public function __invoke(AuditLog $log): void
    {
        try {
            $this->handle($log);
        } catch (Throwable $e) {
            report($e);
        }
    }

    private function handle(AuditLog $log): void
    {
        $action = (string) $log->action;
        $actor = $log->actor_id === null ? null : (string) $log->actor_id;
        $ip = $log->ip === null ? false : (string) $log->ip;
        $ref = ['action' => $action, 'audit_id' => $log->id, 'subject_type' => $log->subject_type, 'subject_id' => $log->subject_id];

        if (isset(self::CODE_FAILURES[$action])) {
            // Signed-in checks (the consent app lock) also count per account.
            $this->monitor->codeFailed(self::CODE_FAILURES[$action], $actor, $actor);

            return;
        }
        $type = match (true) {
            $action === 'two_factor.recovery_code_used' => SecurityEventType::RecoveryCodeUsed,
            $action === 'auth.password_reset', $action === 'auth.access_code_issued' => SecurityEventType::PasswordReset,
            in_array($action, self::PUBLISHED, true) => SecurityEventType::ContentPublished,
            in_array($action, self::AI_SETTINGS, true) => SecurityEventType::AiSettingsChanged,
            self::isAdminChange($log) => SecurityEventType::AdminRoleChanged,
            default => null,
        };
        if ($type === null) {
            return;
        }
        // Whom it is about: the dentist an access code was issued for, otherwise the actor.
        $userId = $action === 'auth.access_code_issued' && $log->subject_type === 'User' ? (string) $log->subject_id : $actor;
        $details = array_filter([...$ref, 'actor_id' => $actor !== $userId ? $actor : null, 'role' => $log->metadata['role'] ?? null,
            'remaining' => $log->metadata['remaining'] ?? null, 'from' => $log->metadata['from'] ?? null, 'to' => $log->metadata['to'] ?? null], fn ($v): bool => $v !== null);

        $this->monitor->record($type, null, $userId, $details, $ip);
    }

    /**
     * Admin accounts and permissions: an admin invited, joining or revoked, an admin account switched on or off, and
     * any action about roles or permissions (`admin.role_changed`).
     */
    private static function isAdminChange(AuditLog $log): bool
    {
        $action = (string) $log->action;
        if (preg_match('/(^|[._])(role|roles|permission|permissions)([._]|$)/', $action) === 1 || str_contains($action, 'role_') || str_contains($action, 'permission')) {
            return true;
        }
        if (str_starts_with($action, 'invitation.')) {
            return in_array($log->metadata['role'] ?? null, [...Role::adminValues(), Role::LEGACY_ADMIN], true);
        }
        if (in_array($action, ['user.activated', 'user.deactivated'], true) && $log->subject_type === 'User') {
            $user = User::query()->withTrashed()->find($log->subject_id);

            return $user !== null && $user->isAdmin();
        }

        return false;
    }
}
