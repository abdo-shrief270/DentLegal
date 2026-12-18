<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Dental Consent: clinics, memberships, grants and patients (DENTAL_CONSENT_PLAN.md §4.2). User rows are never
 * deleted (a purged account stays as a tombstone), so references to users restrict.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('clinics', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('name_ar', 160);
            $table->string('name_en', 160)->nullable();
            $table->string('city', 60)->nullable();
            $table->string('address', 240)->nullable();
            $table->string('phone', 20)->nullable();
            $table->string('licence_no', 40)->nullable();
            $table->uuid('active_logo_id')->nullable(); // → clinic_logos, added with that table
            $table->unsignedSmallInteger('logo_max_height_mm')->default(20);
            $table->boolean('is_demo')->default(false); // demo clinics may use unapproved template versions (§6.6)
            $table->foreignUuid('created_by')->constrained('users')->restrictOnDelete();
            $table->string('status', 12)->default('active');
            $table->timestamps();
        });
        DB::statement("ALTER TABLE clinics ADD CONSTRAINT clinics_status_check CHECK (status IN ('active','archived'))");
        DB::statement('ALTER TABLE clinics ADD CONSTRAINT clinics_logo_height_check CHECK (logo_max_height_mm BETWEEN 12 AND 30)');

        Schema::create('clinic_memberships', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('clinic_id')->constrained('clinics')->cascadeOnDelete();
            $table->foreignUuid('user_id')->constrained('users')->restrictOnDelete();
            $table->string('role', 8);
            $table->string('status', 12)->default('active');
            $table->foreignUuid('invited_by')->nullable()->constrained('users')->restrictOnDelete();
            $table->timestamps();
            $table->unique(['clinic_id', 'user_id']);
            $table->index('user_id');
        });
        DB::statement("ALTER TABLE clinic_memberships ADD CONSTRAINT clinic_memberships_role_check CHECK (role IN ('owner','admin','doctor','staff'))");
        DB::statement("ALTER TABLE clinic_memberships ADD CONSTRAINT clinic_memberships_status_check CHECK (status IN ('active','suspended'))");

        // What a doctor lets one employee do with the doctor's patients and consents in one clinic.
        Schema::create('staff_grants', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('clinic_id')->constrained('clinics')->cascadeOnDelete();
            $table->foreignUuid('staff_user_id')->constrained('users')->restrictOnDelete();
            $table->foreignUuid('doctor_user_id')->constrained('users')->restrictOnDelete();
            $table->foreignUuid('granted_by')->constrained('users')->restrictOnDelete();
            $table->timestamp('revoked_at')->nullable();
            $table->timestamps();
            $table->index(['clinic_id', 'doctor_user_id']);
        });
        DB::statement("ALTER TABLE staff_grants ADD COLUMN permissions text[] NOT NULL DEFAULT '{}'");
        DB::statement("ALTER TABLE staff_grants ADD CONSTRAINT staff_grants_permissions_check CHECK (
            permissions <@ ARRAY['patients.manage','consents.prepare','consents.sign_session','consents.view','consents.download']::text[])");
        DB::statement('ALTER TABLE staff_grants ADD CONSTRAINT staff_grants_parties_check CHECK (staff_user_id <> doctor_user_id)');
        // At most one grant in force per employee and doctor in a clinic.
        DB::statement('CREATE UNIQUE INDEX staff_grants_active_unique ON staff_grants (clinic_id, staff_user_id, doctor_user_id) WHERE revoked_at IS NULL');

        Schema::create('patients', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('doctor_id')->constrained('users')->restrictOnDelete();
            $table->foreignUuid('clinic_id')->constrained('clinics')->restrictOnDelete();
            $table->text('full_name'); // encrypted (application level)
            $table->foreignUuid('created_by')->constrained('users')->restrictOnDelete();
            $table->timestamps();
            $table->softDeletes();
            // Child rows carry (patient, doctor, clinic) as one foreign key, so they can't point across doctors.
            $table->unique(['id', 'doctor_id', 'clinic_id']);
            $table->index(['doctor_id', 'clinic_id', 'created_at']);
        });

        Schema::create('patient_identifiers', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->uuid('patient_id');
            $table->uuid('doctor_id');
            $table->uuid('clinic_id');
            $table->string('type', 16);
            $table->text('value'); // encrypted (application level)
            $table->char('value_hash', 64); // keyed hash for exact search; never the plain value
            $table->string('last4', 4)->nullable();
            $table->timestamps();
            $table->foreign(['patient_id', 'doctor_id', 'clinic_id'])->references(['id', 'doctor_id', 'clinic_id'])->on('patients')->cascadeOnDelete();
            $table->unique(['patient_id', 'type']);
            $table->index(['doctor_id', 'clinic_id', 'type', 'value_hash']);
        });
        DB::statement("ALTER TABLE patient_identifiers ADD CONSTRAINT patient_identifiers_type_check CHECK (type IN ('national_id','medical_file_no'))");
        // One national ID per doctor and clinic. File numbers may repeat: the user decides after a warning (§7).
        DB::statement("CREATE UNIQUE INDEX patient_identifiers_national_id_unique ON patient_identifiers (doctor_id, clinic_id, value_hash) WHERE type = 'national_id'");

        // Keyed hashes of the name's words and word prefixes: name search without readable names (DC-D4).
        Schema::create('patient_name_tokens', function (Blueprint $table): void {
            $table->foreignUuid('patient_id')->constrained('patients')->cascadeOnDelete();
            $table->char('token_hash', 64);
            $table->primary(['patient_id', 'token_hash']);
            $table->index('token_hash');
        });
    }

    public function down(): void
    {
        foreach (['patient_name_tokens', 'patient_identifiers', 'patients', 'staff_grants', 'clinic_memberships', 'clinics'] as $t) {
            Schema::dropIfExists($t);
        }
    }
};
