<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/**
 * Two migrations of 19 Dec each replaced consent_insert_only(): one lets an examination sheet get its patient once
 * (§9.4), the other lets the temporary signature be deleted (§11). This one keeps both rules.
 */
return new class extends Migration
{
    public function up(): void
    {
        if (DB::getDriverName() !== 'pgsql') {
            return;
        }

        DB::unprepared(<<<'SQL'
            CREATE OR REPLACE FUNCTION consent_insert_only() RETURNS trigger AS $$
            BEGIN
                -- Not evidence, so they may go: the examination-sheet image (§9.4) and the temporary signature (§11).
                IF TG_TABLE_NAME = 'consent_files' AND TG_OP = 'DELETE' THEN
                    IF OLD.kind IN ('exam_sheet','signature') THEN
                        RETURN OLD;
                    END IF;
                END IF;
                -- A confirmed examination sheet is linked to its patient once; nothing else on the row may change.
                IF TG_TABLE_NAME = 'consent_files' AND TG_OP = 'UPDATE' THEN
                    IF OLD.kind = 'exam_sheet' AND OLD.patient_id IS NULL AND NEW.patient_id IS NOT NULL
                        AND to_jsonb(NEW) - 'patient_id' = to_jsonb(OLD) - 'patient_id' THEN
                        RETURN NEW;
                    END IF;
                END IF;
                RAISE EXCEPTION '% is insert-only', TG_TABLE_NAME USING ERRCODE = 'insufficient_privilege';
            END;
            $$ LANGUAGE plpgsql;
        SQL);
    }

    public function down(): void
    {
        if (DB::getDriverName() !== 'pgsql') {
            return;
        }

        // Back to the signing-session version (2026_12_19_110100).
        DB::unprepared(<<<'SQL'
            CREATE OR REPLACE FUNCTION consent_insert_only() RETURNS trigger AS $$
            BEGIN
                IF TG_TABLE_NAME = 'consent_files' AND TG_OP = 'DELETE' THEN
                    IF OLD.kind IN ('exam_sheet','signature') THEN
                        RETURN OLD;
                    END IF;
                END IF;
                RAISE EXCEPTION '% is insert-only', TG_TABLE_NAME USING ERRCODE = 'insufficient_privilege';
            END;
            $$ LANGUAGE plpgsql;
        SQL);
    }
};
