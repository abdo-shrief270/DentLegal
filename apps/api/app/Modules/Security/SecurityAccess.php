<?php

declare(strict_types=1);

namespace App\Modules\Security;

use App\Modules\Identity\Enums\AdminPermission;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Models\User;

/**
 * Who sees «الأمان والمراقبة» and who gets the daily security digest: the holders of `admin.security.view`
 * (AdminPermission::SecurityView; super admins and auditors in AdminAccess::MATRIX). The routes check the same
 * permission with its middleware; nothing here names a role.
 */
final class SecurityAccess
{
    public static function canView(User $user): bool
    {
        return $user->can(AdminPermission::SecurityView->value);
    }

    /** @return list<string> active holders of the permission, then the configured extra recipients, without repeats */
    public static function digestRecipients(): array
    {
        $admins = User::query()->permission(AdminPermission::SecurityView->value)->where('status', UserStatus::Active)->whereNotNull('email')->pluck('email')->all();
        $extra = [...(array) config('dentlegal.security.digest_recipients'), ...(array) config('dentlegal.ai_health.recipients')];

        return array_values(array_unique(array_map(fn ($e): string => mb_strtolower((string) $e), [...$admins, ...$extra])));
    }
}
