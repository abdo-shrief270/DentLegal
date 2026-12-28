<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Security events (docs/runbook.md «تنبيهات الأمان»): repeated failures, lock-outs, new portal devices, admin and content
 * changes, AI usage spikes. Append-only like audit_logs: rows past the audit retention (two years) may be deleted by
 * the retention job, nothing else can change or remove them. Details hold counts and ids only, never codes or text.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('security_events', function (Blueprint $table): void {
            $table->id();
            $table->string('type', 48);
            $table->string('severity', 8);
            $table->uuid('user_id')->nullable();
            // Stored as the audit log stores it (request()->ip(), behind the trusted proxy).
            $table->ipAddress('ip')->nullable();
            $table->jsonb('details')->default('{}');
            $table->timestampTz('created_at')->useCurrent();
            $table->index(['type', 'created_at']);
            $table->index(['user_id', 'created_at']);
        });
        DB::statement("ALTER TABLE security_events ADD CONSTRAINT security_events_severity_check CHECK (severity IN ('low','medium','high'))");
        DB::statement('CREATE INDEX security_events_created_brin ON security_events USING brin (created_at)');

        DB::unprepared(<<<'SQL'
            CREATE OR REPLACE FUNCTION security_events_append_only() RETURNS trigger AS $$
            BEGIN
                IF TG_OP = 'DELETE' AND OLD.created_at < now() - interval '2 years' THEN
                    RETURN OLD;
                END IF;
                RAISE EXCEPTION 'security_events is append-only' USING ERRCODE = 'insufficient_privilege';
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER security_events_no_update_delete BEFORE UPDATE OR DELETE ON security_events
                FOR EACH ROW EXECUTE FUNCTION security_events_append_only();
            CREATE TRIGGER security_events_no_truncate BEFORE TRUNCATE ON security_events
                FOR EACH STATEMENT EXECUTE FUNCTION security_events_append_only();
        SQL);
    }

    public function down(): void
    {
        Schema::dropIfExists('security_events');
        DB::unprepared('DROP FUNCTION IF EXISTS security_events_append_only()');
    }
};
