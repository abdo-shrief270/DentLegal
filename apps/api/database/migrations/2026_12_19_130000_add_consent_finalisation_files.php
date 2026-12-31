<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Finalisation (docs/dental-consent-api.md §12.1).
 *
 * - `consent_snapshots.json_file_id`: the JSON export written with the PDF, so every file finalisation stores is
 *   referenced by the record (`pdf_file_id`) or its snapshot (`logo_file_id`, `json_file_id`).
 * - consent_insert_only() keeps both earlier exceptions (deleting an examination sheet or a temporary signature; linking
 *   a sheet to its patient once) and adds one: a `final_pdf`, `json_export` or `logo_snapshot` row that nothing
 *   references may be deleted. Those are the leftovers of a finalisation that failed before its second transaction
 *   committed, removed by `dc:files:prune-orphans`. A referenced one stays insert-only (the foreign keys refuse too).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('consent_snapshots', function (Blueprint $table): void {
            $table->uuid('json_file_id')->nullable();
            $table->foreign(['json_file_id', 'consent_id'])->references(['id', 'consent_id'])->on('consent_files')->restrictOnDelete();
        });

        if (DB::getDriverName() !== 'pgsql') {
            return;
        }

        DB::unprepared(<<<'SQL'
            CREATE OR REPLACE FUNCTION consent_insert_only() RETURNS trigger AS $$
            BEGIN
                IF TG_TABLE_NAME = 'consent_files' AND TG_OP = 'DELETE' THEN
                    -- Not evidence, so they may go: the examination-sheet image (§9.4) and the temporary signature (§11).
                    IF OLD.kind IN ('exam_sheet','signature') THEN
                        RETURN OLD;
                    END IF;
                    -- What a failed finalisation left behind (§12.1): a file no record or snapshot points at.
                    IF OLD.kind IN ('final_pdf','json_export','logo_snapshot')
                        AND NOT EXISTS (SELECT 1 FROM consent_records r WHERE r.pdf_file_id = OLD.id)
                        AND NOT EXISTS (SELECT 1 FROM consent_snapshots s WHERE s.logo_file_id = OLD.id OR s.json_file_id = OLD.id) THEN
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
        if (DB::getDriverName() === 'pgsql') {
            // Back to 2026_12_19_120000.
            DB::unprepared(<<<'SQL'
                CREATE OR REPLACE FUNCTION consent_insert_only() RETURNS trigger AS $$
                BEGIN
                    IF TG_TABLE_NAME = 'consent_files' AND TG_OP = 'DELETE' THEN
                        IF OLD.kind IN ('exam_sheet','signature') THEN
                            RETURN OLD;
                        END IF;
                    END IF;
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

        Schema::table('consent_snapshots', function (Blueprint $table): void {
            $table->dropForeign(['json_file_id', 'consent_id']);
            $table->dropColumn('json_file_id');
        });
    }
};
