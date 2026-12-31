<?php

declare(strict_types=1);

namespace App\Modules\Identity\Support;

use App\Modules\Identity\Enums\AdminPermission as P;
use App\Modules\Identity\Enums\Role;
use Illuminate\Support\Facades\DB;
use Spatie\Permission\Models\Permission;
use Spatie\Permission\Models\Role as RoleModel;
use Spatie\Permission\PermissionRegistrar;

/**
 * Which admin role holds which permission (docs/admin-guide-ar.md, «المشرفون والصلاحيات»), and the idempotent sync
 * that writes it to the spatie tables. Runs from a migration (so a deploy never leaves an admin without access) and
 * from RoleSeeder (every environment, `--force` on production).
 */
final class AdminAccess
{
    /** @var array<string, list<P>> role value => permissions; super_admin has every permission. */
    public const MATRIX = [
        'content_admin' => [P::Access, P::KnowledgeManage, P::ConsentLibraryManage, P::NdaManage],
        'support_admin' => [
            P::Access, P::AccountsView, P::AccountsManage, P::ClinicsView, P::ClinicsManage, P::FeedbackView, P::FeedbackManage, P::CreditsView,
        ],
        'finance_admin' => [P::Access, P::AccountsView, P::CreditsView, P::CreditsManage, P::AiSpendView, P::AiSpendManage],
        'auditor' => [P::Access, P::AuditView, P::AiLogView, P::SecurityView, P::ClinicsView, P::FeedbackView, P::CreditsView, P::AiSpendView],
    ];

    /** @return list<string> */
    public static function permissionsOf(Role $role): array
    {
        if ($role === Role::SuperAdmin) {
            return P::values();
        }

        return array_map(fn (P $p): string => $p->value, self::MATRIX[$role->value] ?? []);
    }

    /** Creates every role and admin permission, gives each admin role its set and moves legacy `admin` users and invitations. */
    public static function sync(): void
    {
        $registrar = app(PermissionRegistrar::class);
        $registrar->forgetCachedPermissions();
        foreach (P::cases() as $permission) {
            Permission::findOrCreate($permission->value, 'web');
        }
        foreach (Role::cases() as $role) {
            $model = RoleModel::findOrCreate($role->value, 'web');
            if ($role->isAdmin()) {
                $model->syncPermissions(self::permissionsOf($role));
            }
        }
        self::migrateLegacyAdmins();
        $registrar->forgetCachedPermissions();
    }

    /** Every holder of the old `admin` role becomes super_admin; open and past admin invitations follow. */
    private static function migrateLegacyAdmins(): void
    {
        DB::table('invitations')->where('role', Role::LEGACY_ADMIN)->update(['role' => Role::SuperAdmin->value]);

        $legacy = RoleModel::query()->where('name', Role::LEGACY_ADMIN)->where('guard_name', 'web')->first();
        if ($legacy === null) {
            return;
        }
        $super = RoleModel::findByName(Role::SuperAdmin->value, 'web');
        $table = (string) (config('permission.table_names.model_has_roles') ?: 'model_has_roles');
        $roleKey = (string) (config('permission.column_names.role_pivot_key') ?: 'role_id');
        DB::transaction(function () use ($legacy, $super, $table, $roleKey): void {
            $holders = DB::table($table)->where($roleKey, $legacy->getKey())->get();
            foreach ($holders as $row) {
                $values = (array) $row;
                $values[$roleKey] = $super->getKey();
                DB::table($table)->insertOrIgnore($values);
            }
            DB::table($table)->where($roleKey, $legacy->getKey())->delete();
            $legacy->delete();
        });
    }
}
