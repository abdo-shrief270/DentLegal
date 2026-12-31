<?php

declare(strict_types=1);

namespace App\Modules\Identity\Support;

use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;

/** Rules shared by everything that changes an admin account: there is always at least one active super admin. */
final class AdminTeam
{
    /** Active super admins other than $user. Call inside a transaction: the rows are locked against a parallel change. */
    public static function otherActiveSuperAdmins(User $user): int
    {
        // Locked rows, not an aggregate: PostgreSQL refuses FOR UPDATE with count().
        $ids = User::query()->role(Role::SuperAdmin->value)->where('status', UserStatus::Active->value)
            ->whereKeyNot($user->getKey())->lockForUpdate()->pluck('users.id')->all();

        return count($ids);
    }

    public static function assertNotLastSuperAdmin(User $user): void
    {
        if ($user->hasRole(Role::SuperAdmin->value) && $user->status === UserStatus::Active && self::otherActiveSuperAdmins($user) === 0) {
            throw ApiException::forbidden('last_super_admin', 'لا يمكن إيقاف آخر مشرف عام أو تغيير دوره. أضف مشرفًا عامًا آخر أولًا.');
        }
    }
}
