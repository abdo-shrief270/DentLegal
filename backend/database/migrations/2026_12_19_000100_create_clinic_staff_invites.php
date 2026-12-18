<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Dental Consent staff access codes (docs/dental-consent-api.md §2). A clinic invites an employee into one membership,
 * so the code belongs to that membership and lives in its own table rather than in the platform `invitations`, which
 * the admin dashboard lists and the dentist activation reads. The code is stored only as a keyed hash.
 */
return new class extends Migration
{
    public function up(): void
    {
        // An invited employee is a member whose code has not been used yet.
        DB::statement('ALTER TABLE clinic_memberships DROP CONSTRAINT clinic_memberships_status_check');
        DB::statement("ALTER TABLE clinic_memberships ADD CONSTRAINT clinic_memberships_status_check CHECK (status IN ('active','suspended','pending'))");

        Schema::create('clinic_staff_invites', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('membership_id')->constrained('clinic_memberships')->cascadeOnDelete();
            $table->char('code_hash', 64)->unique();
            $table->timestamp('expires_at');
            $table->timestamp('used_at')->nullable();
            $table->timestamp('revoked_at')->nullable();
            $table->foreignUuid('created_by')->constrained('users')->restrictOnDelete();
            $table->timestamp('created_at')->useCurrent();
        });
        // A new code replaces the previous one: at most one open code per membership.
        DB::statement('CREATE UNIQUE INDEX clinic_staff_invites_open_unique ON clinic_staff_invites (membership_id) WHERE used_at IS NULL AND revoked_at IS NULL');
    }

    public function down(): void
    {
        Schema::dropIfExists('clinic_staff_invites');
        DB::statement("UPDATE clinic_memberships SET status = 'suspended' WHERE status = 'pending'");
        DB::statement('ALTER TABLE clinic_memberships DROP CONSTRAINT clinic_memberships_status_check');
        DB::statement("ALTER TABLE clinic_memberships ADD CONSTRAINT clinic_memberships_status_check CHECK (status IN ('active','suspended'))");
    }
};
