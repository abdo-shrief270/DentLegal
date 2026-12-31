<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Dental Consent records (docs/dental-consent-api.md §8): what creating a consent stores beyond the tables of
 * DENTAL_CONSENT_PLAN.md §4.2.
 *
 * - `consent_number_sequences`: one row per year, bumped with an upsert inside the create transaction. The row lock
 *   serialises concurrent creates of that year until commit, and a rollback gives the number back, so numbers are
 *   unique and without gaps in commit order (a Postgres sequence would leave gaps and need one object per year).
 * - `consent_records.is_minor` drives guardian sections; `uses_draft_content` is fixed at composition time, because a
 *   draft published later would otherwise change the answer.
 * - `consent_procedures.placeholders`: the tooth or area the doctor typed for that procedure (never patient identity).
 * - `treatment_episodes.idempotency_key`: one episode per doctor, clinic and key, so a double tap creates nothing twice.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('consent_number_sequences', function (Blueprint $table): void {
            $table->unsignedSmallInteger('year')->primary();
            $table->unsignedInteger('last_value');
        });
        DB::statement('ALTER TABLE consent_number_sequences ADD CONSTRAINT consent_number_sequences_range CHECK (last_value BETWEEN 1 AND 999999)');

        Schema::table('consent_records', function (Blueprint $table): void {
            $table->boolean('is_minor')->default(false);
            $table->boolean('uses_draft_content')->default(false);
            $table->index(['doctor_id', 'clinic_id', 'created_at']);
        });

        Schema::table('consent_procedures', function (Blueprint $table): void {
            $table->jsonb('placeholders')->default('{}');
        });

        Schema::table('treatment_episodes', function (Blueprint $table): void {
            $table->string('idempotency_key', 100)->nullable();
            $table->unique(['doctor_id', 'clinic_id', 'idempotency_key']);
        });
    }

    public function down(): void
    {
        Schema::table('treatment_episodes', function (Blueprint $table): void {
            $table->dropUnique(['doctor_id', 'clinic_id', 'idempotency_key']);
            $table->dropColumn('idempotency_key');
        });
        Schema::table('consent_procedures', function (Blueprint $table): void {
            $table->dropColumn('placeholders');
        });
        Schema::table('consent_records', function (Blueprint $table): void {
            $table->dropIndex(['doctor_id', 'clinic_id', 'created_at']);
            $table->dropColumn(['is_minor', 'uses_draft_content']);
        });
        Schema::dropIfExists('consent_number_sequences');
    }
};
