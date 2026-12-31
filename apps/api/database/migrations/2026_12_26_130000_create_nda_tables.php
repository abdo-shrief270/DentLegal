<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * «اتفاقية عدم الإفصاح» for dentists (docs/nda-api.md): versioned texts written by the admin and the dentists'
 * acceptances. A published version never changes (its text is what was accepted); acceptances are append-only and go
 * only with the account itself (purge or hard delete).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('nda_versions', function (Blueprint $table) {
            $table->uuid('id')->primary();
            $table->unsignedInteger('version')->unique();
            $table->string('title', 200);
            $table->text('body_ar');
            $table->text('body_en')->nullable();
            $table->char('content_sha256', 64)->nullable(); // set when published
            $table->timestampTz('published_at')->nullable();
            $table->foreignUuid('published_by')->nullable()->constrained('users');
            $table->foreignUuid('created_by')->nullable()->constrained('users');
            $table->timestamps();
            $table->index('published_at');
        });
        // At most one draft at a time.
        DB::statement('CREATE UNIQUE INDEX nda_versions_one_draft ON nda_versions ((true)) WHERE published_at IS NULL');

        Schema::create('nda_acceptances', function (Blueprint $table) {
            $table->id();
            $table->foreignUuid('user_id')->constrained('users')->cascadeOnDelete();
            $table->foreignUuid('nda_version_id')->constrained('nda_versions');
            $table->unsignedInteger('version');
            $table->char('content_sha256', 64);
            $table->string('signer_name', 200)->nullable();
            $table->timestampTz('accepted_at')->useCurrent();
            $table->ipAddress('ip')->nullable();
            $table->string('user_agent', 255)->nullable();
            $table->string('app_version', 40)->nullable();
            $table->string('platform', 8)->nullable();
            $table->unique(['user_id', 'nda_version_id']);
            $table->index(['nda_version_id', 'accepted_at']);
        });

        if (DB::getDriverName() !== 'pgsql') {
            return;
        }

        DB::unprepared(<<<'SQL'
            CREATE OR REPLACE FUNCTION nda_versions_published_frozen() RETURNS trigger AS $$
            BEGIN
                IF OLD.published_at IS NULL THEN
                    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
                END IF;
                RAISE EXCEPTION 'a published nda_versions row cannot change' USING ERRCODE = 'insufficient_privilege';
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER nda_versions_frozen BEFORE UPDATE OR DELETE ON nda_versions
                FOR EACH ROW EXECUTE FUNCTION nda_versions_published_frozen();

            CREATE OR REPLACE FUNCTION nda_acceptances_append_only() RETURNS trigger AS $$
            BEGIN
                -- Only with the account: a purged tombstone, or the user row itself being deleted (the cascade).
                IF TG_OP = 'DELETE' AND NOT EXISTS (SELECT 1 FROM users WHERE id = OLD.user_id AND purged_at IS NULL) THEN
                    RETURN OLD;
                END IF;
                RAISE EXCEPTION 'nda_acceptances is append-only' USING ERRCODE = 'insufficient_privilege';
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER nda_acceptances_no_update_delete BEFORE UPDATE OR DELETE ON nda_acceptances
                FOR EACH ROW EXECUTE FUNCTION nda_acceptances_append_only();
            CREATE TRIGGER nda_acceptances_no_truncate BEFORE TRUNCATE ON nda_acceptances
                FOR EACH STATEMENT EXECUTE FUNCTION nda_acceptances_append_only();
        SQL);
    }

    public function down(): void
    {
        Schema::dropIfExists('nda_acceptances');
        Schema::dropIfExists('nda_versions');
        if (DB::getDriverName() === 'pgsql') {
            DB::unprepared('DROP FUNCTION IF EXISTS nda_acceptances_append_only(); DROP FUNCTION IF EXISTS nda_versions_published_frozen();');
        }
    }
};
