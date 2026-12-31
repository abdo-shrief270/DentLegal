<?php

namespace Database\Seeders;

use App\Modules\Identity\Support\AdminAccess;
use Illuminate\Database\Seeder;

/**
 * Roles and admin permissions are part of the schema: run in every environment (migrate --seed, and in tests).
 * Idempotent; also moves any remaining legacy `admin` user to super_admin.
 */
class RoleSeeder extends Seeder
{
    public function run(): void
    {
        AdminAccess::sync();
    }
}
