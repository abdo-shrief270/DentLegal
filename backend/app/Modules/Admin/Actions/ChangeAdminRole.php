<?php

declare(strict_types=1);

namespace App\Modules\Admin\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\User;
use App\Modules\Identity\Support\AdminAccess;
use App\Modules\Identity\Support\AdminTeam;
use App\Support\Api\ApiException;
use Illuminate\Support\Facades\DB;

/**
 * «تغيير الدور» on «المشرفون والصلاحيات»: moves an admin account to another admin role. Never your own account and
 * never the last active super admin. Every change is audited; a change that takes any permission away signs the
 * account out everywhere (dashboard sessions and API tokens), so the old permissions do not live on in a session.
 */
final class ChangeAdminRole
{
    public function __construct(private readonly AuditLogger $audit) {}

    public function __invoke(User $actor, User $user, Role $to): User
    {
        if (! $to->isAdmin()) {
            throw ApiException::invalidState('هذا ليس دورًا إداريًا.');
        }
        if ($user->id === $actor->id) {
            throw ApiException::forbidden('cannot_change_self', 'لا يمكنك تغيير دورك.');
        }
        $from = $user->adminRole() ?? throw ApiException::invalidState('هذا الحساب ليس حساب إدارة.');
        if ($from === $to) {
            return $user;
        }

        return DB::transaction(function () use ($actor, $user, $from, $to): User {
            if ($from === Role::SuperAdmin) {
                AdminTeam::assertNotLastSuperAdmin($user);
            }
            $user->syncRoles([$to->value]);
            $lost = array_values(array_diff(AdminAccess::permissionsOf($from), AdminAccess::permissionsOf($to)));
            if ($lost !== []) {
                $user->tokens()->delete();
                DB::table('sessions')->where('user_id', $user->id)->delete();
            }
            $this->audit->record('admin.role_changed', $actor, $user, [
                'from' => $from->value, 'to' => $to->value, 'downgrade' => $lost !== [], 'sessions_revoked' => $lost !== [],
            ]);

            return $user;
        });
    }
}
