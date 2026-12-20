<?php

declare(strict_types=1);

use Database\Seeders\RoleSeeder;
use Illuminate\Database\Migrations\Migration;

/**
 * Roles are part of the schema, but production never runs seeders: the deploy only migrates. The `clinic_staff`
 * role (Dental Consent, v1.9.0) was therefore missing there, and every POST /auth/login answered 500 because the
 * role scope refuses an unknown role. Creating every role here (idempotent) keeps production in step; a future role
 * added to the enum needs another migration like this one.
 */
return new class extends Migration
{
    public function up(): void
    {
        (new RoleSeeder)->run();
    }

    public function down(): void
    {
        // Roles stay: users may hold them.
    }
};
