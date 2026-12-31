<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Optional witnesses on a consent (docs/dental-consent-api.md §11.1), like the «الشهود / Witnesses» table of the
 * clinic's paper forms: up to two, each with a full name (encrypted by the application, like the signatory's) and a
 * drawn signature stored as a temporary `consent_files` row of kind `signature`, exactly like the signatory's.
 *
 * - At most two per consent (the guard counts on insert; the application checks it first under the record's lock).
 * - `signature_sha256` stays when the temporary file goes (after the final PDF holds it), and the file must carry it.
 * - Once the consent is signed the only change a witness row accepts is dropping its signature file; nothing is added
 *   or removed any more.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('consent_witnesses', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('consent_id')->constrained('consent_records')->cascadeOnDelete();
            $table->text('full_name'); // encrypted (application level)
            $table->uuid('signature_file_id')->nullable();
            $table->char('signature_sha256', 64);
            $table->timestamp('signed_at');
            $table->uuid('created_by');
            $table->timestamps();
            $table->index('consent_id');
            // A witness can only point at files of its own consent.
            $table->foreign(['signature_file_id', 'consent_id'])->references(['id', 'consent_id'])->on('consent_files')->restrictOnDelete();
        });

        if (DB::getDriverName() !== 'pgsql') {
            return;
        }

        DB::unprepared(<<<'SQL'
            CREATE OR REPLACE FUNCTION consent_witnesses_guard() RETURNS trigger AS $$
            DECLARE
                consent uuid := CASE WHEN TG_OP = 'DELETE' THEN OLD.consent_id ELSE NEW.consent_id END;
                file_columns text[] := ARRAY['signature_file_id','updated_at'];
            BEGIN
                IF EXISTS (SELECT 1 FROM consent_records c WHERE c.id = consent AND c.signed_at IS NOT NULL)
                    OR (TG_OP = 'UPDATE' AND EXISTS (SELECT 1 FROM consent_records c WHERE c.id = OLD.consent_id AND c.signed_at IS NOT NULL)) THEN
                    -- Dropping the temporary signature file once the PDF holds it is the one change left.
                    IF TG_OP = 'UPDATE' AND NEW.signature_file_id IS NULL AND OLD.signature_file_id IS NOT NULL
                        AND to_jsonb(NEW) - file_columns = to_jsonb(OLD) - file_columns THEN
                        RETURN NEW;
                    END IF;
                    RAISE EXCEPTION 'consent_witnesses: a signed consent is immutable' USING ERRCODE = 'insufficient_privilege';
                END IF;
                IF TG_OP = 'DELETE' THEN
                    RETURN OLD;
                END IF;
                IF TG_OP = 'INSERT' AND (SELECT count(*) FROM consent_witnesses w WHERE w.consent_id = NEW.consent_id) >= 2 THEN
                    RAISE EXCEPTION 'consent_witnesses: at most two witnesses per consent' USING ERRCODE = 'check_violation';
                END IF;
                IF NEW.signature_file_id IS NOT NULL AND NOT EXISTS (
                        SELECT 1 FROM consent_files f
                        WHERE f.id = NEW.signature_file_id AND f.kind = 'signature' AND f.sha256 = NEW.signature_sha256) THEN
                    RAISE EXCEPTION 'consent_witnesses: a drawing column needs a file of its own kind with the same hash' USING ERRCODE = 'check_violation';
                END IF;
                RETURN NEW;
            END;
            $$ LANGUAGE plpgsql;

            CREATE TRIGGER consent_witnesses_rules BEFORE INSERT OR UPDATE OR DELETE ON consent_witnesses
                FOR EACH ROW EXECUTE FUNCTION consent_witnesses_guard();
            CREATE TRIGGER consent_witnesses_no_truncate BEFORE TRUNCATE ON consent_witnesses
                FOR EACH STATEMENT EXECUTE FUNCTION consent_insert_only();
        SQL);
    }

    public function down(): void
    {
        if (DB::getDriverName() === 'pgsql') {
            DB::unprepared(<<<'SQL'
                DROP TRIGGER IF EXISTS consent_witnesses_no_truncate ON consent_witnesses;
                DROP TRIGGER IF EXISTS consent_witnesses_rules ON consent_witnesses;
                DROP FUNCTION IF EXISTS consent_witnesses_guard();
            SQL);
        }
        Schema::dropIfExists('consent_witnesses');
    }
};
