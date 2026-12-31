<?php

declare(strict_types=1);

use App\Modules\Identity\Support\AdminAccess;
use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;
use Spatie\Permission\PermissionRegistrar;

/**
 * Admin roles (docs/admin-guide-ar.md, «المشرفون والصلاحيات»): the single `admin` role becomes five roles with
 * permissions. Runs the same idempotent sync as RoleSeeder, so on deploy every existing admin is a super_admin
 * before the new code serves a request, even if RoleSeeder is not run.
 */
return new class extends Migration
{
    public function up(): void
    {
        DB::statement('ALTER TABLE invitations DROP CONSTRAINT IF EXISTS invitations_role_check');
        AdminAccess::sync();
        DB::statement("ALTER TABLE invitations ADD CONSTRAINT invitations_role_check CHECK (role IN ('dentist','lawyer','super_admin','content_admin','support_admin','finance_admin','auditor'))");
    }

    public function down(): void
    {
        DB::statement('ALTER TABLE invitations DROP CONSTRAINT IF EXISTS invitations_role_check');
        $admin = DB::table('roles')->where('name', 'admin')->where('guard_name', 'web')->value('id')
            ?? DB::table('roles')->insertGetId(['name' => 'admin', 'guard_name' => 'web', 'created_at' => now(), 'updated_at' => now()]);
        $adminRoles = DB::table('roles')->whereIn('name', ['super_admin', 'content_admin', 'support_admin', 'finance_admin', 'auditor'])->pluck('id');
        foreach (DB::table('model_has_roles')->whereIn('role_id', $adminRoles)->get() as $row) {
            DB::table('model_has_roles')->insertOrIgnore(['role_id' => $admin, 'model_type' => $row->model_type, 'model_id' => $row->model_id]);
        }
        DB::table('invitations')->whereIn('role', ['super_admin', 'content_admin', 'support_admin', 'finance_admin', 'auditor'])->update(['role' => 'admin']);
        DB::statement("ALTER TABLE invitations ADD CONSTRAINT invitations_role_check CHECK (role IN ('dentist','lawyer','admin'))");
        app(PermissionRegistrar::class)->forgetCachedPermissions();
    }
};
