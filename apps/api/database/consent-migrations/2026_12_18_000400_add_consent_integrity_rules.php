<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/**
 * Dental Consent: the rules the database itself enforces (DENTAL_CONSENT_PLAN.md §4.4), so a bug in the application
 * can't produce a false "signed" record, change a signed one or reuse a drawing. Same trigger pattern as audit_logs.
 */
return new class extends Migration
{
    public function up(): void
    {
        // No false "signed": the record must carry everything finalisation produces. Withdrawn and superseded
        // records were signed first, so the same holds for them; signed_at never appears on any other status.
        DB::statement("ALTER TABLE consent_records ADD CONSTRAINT consent_records_signed_check CHECK (
            status NOT IN ('signed','withdrawn','superseded') OR (
                signed_at IS NOT NULL AND finalized_by IS NOT NULL AND pdf_file_id IS NOT NULL
                AND pdf_sha256 IS NOT NULL AND patient_ack_at IS NOT NULL))");
        DB::statement("ALTER TABLE consent_records ADD CONSTRAINT consent_records_signed_at_check CHECK (
            signed_at IS NULL OR status IN ('signed','withdrawn','superseded'))");

        // No reuse of drawings: the same image can't be stored twice as a signature or as a fingerprint drawing.
        DB::statement("CREATE UNIQUE INDEX consent_files_drawing_unique ON consent_files (kind, sha256) WHERE kind IN ('signature','fingerprint')");

        DB::unprepared(<<<'SQL'
            -- Checked at commit, so finalisation can write the record and its rows in any order.
            CREATE OR REPLACE FUNCTION consent_records_require_signatory() RETURNS trigger AS $$
            BEGIN
                IF NOT EXISTS (
                    SELECT 1 FROM consent_signatories s
                    WHERE s.consent_id = NEW.id AND s.role IN ('patient','guardian')
                        AND s.signature_file_id IS NOT NULL AND s.fingerprint_file_id IS NOT NULL
                ) THEN
                    RAISE EXCEPTION 'consent_records: a signed consent needs a patient or guardian signature and fingerprint drawing'
                        USING ERRCODE = 'check_violation';
                END IF;
                RETURN NULL;
            END;
            $$ LANGUAGE plpgsql;
            CREATE CONSTRAINT TRIGGER consent_records_signed_signatory AFTER INSERT OR UPDATE ON consent_records
                DEFERRABLE INITIALLY DEFERRED FOR EACH ROW WHEN (NEW.status = 'signed')
                EXECUTE FUNCTION consent_records_require_signatory();

            -- Once signed, a record only moves to withdrawn or superseded, with that transition's timestamp.
            CREATE OR REPLACE FUNCTION consent_records_immutable() RETURNS trigger AS $$
            DECLARE
                open_columns text[] := ARRAY['status','withdrawn_at','superseded_at','updated_at'];
            BEGIN
                IF TG_OP = 'UPDATE' AND OLD.status = 'signed' AND NEW.status IN ('withdrawn','superseded')
                    AND to_jsonb(NEW) - open_columns = to_jsonb(OLD) - open_columns THEN
                    RETURN NEW;
                END IF;
                RAISE EXCEPTION 'consent_records: a signed consent is immutable' USING ERRCODE = 'insufficient_privilege';
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER consent_records_no_change_after_signing BEFORE UPDATE OR DELETE ON consent_records
                FOR EACH ROW WHEN (OLD.signed_at IS NOT NULL) EXECUTE FUNCTION consent_records_immutable();

            -- A general-anaesthesia consent hangs off a treatment consent; the foreign key keeps both in one episode.
            CREATE OR REPLACE FUNCTION consent_records_ga_link() RETURNS trigger AS $$
            BEGIN
                IF NEW.parent_id IS NULL OR NOT EXISTS (
                    SELECT 1 FROM consent_records p
                    WHERE p.id = NEW.parent_id AND p.kind = 'treatment' AND p.episode_id = NEW.episode_id
                ) THEN
                    RAISE EXCEPTION 'consent_records: a GA consent needs a treatment consent of the same episode as its parent'
                        USING ERRCODE = 'check_violation';
                END IF;
                RETURN NEW;
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER consent_records_ga_parent BEFORE INSERT OR UPDATE ON consent_records
                FOR EACH ROW WHEN (NEW.kind = 'ga') EXECUTE FUNCTION consent_records_ga_link();
            -- The other side of the link: a record with a GA consent under it stays a treatment consent.
            CREATE OR REPLACE FUNCTION consent_records_keep_ga_parent() RETURNS trigger AS $$
            BEGIN
                IF EXISTS (SELECT 1 FROM consent_records c WHERE c.parent_id = OLD.id AND c.kind = 'ga') THEN
                    RAISE EXCEPTION 'consent_records: this record is the parent of a GA consent' USING ERRCODE = 'check_violation';
                END IF;
                RETURN NEW;
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER consent_records_ga_parent_kind BEFORE UPDATE OF kind ON consent_records
                FOR EACH ROW WHEN (OLD.kind = 'treatment' AND NEW.kind <> 'treatment')
                EXECUTE FUNCTION consent_records_keep_ga_parent();

            -- Insert-only tables.
            CREATE OR REPLACE FUNCTION consent_insert_only() RETURNS trigger AS $$
            BEGIN
                -- The examination-sheet image is not evidence and is removed after the patient is confirmed (§7).
                IF TG_TABLE_NAME = 'consent_files' AND TG_OP = 'DELETE' THEN
                    IF OLD.kind = 'exam_sheet' THEN
                        RETURN OLD;
                    END IF;
                END IF;
                RAISE EXCEPTION '% is insert-only', TG_TABLE_NAME USING ERRCODE = 'insufficient_privilege';
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER consent_snapshots_no_update_delete BEFORE UPDATE OR DELETE ON consent_snapshots
                FOR EACH ROW EXECUTE FUNCTION consent_insert_only();
            CREATE TRIGGER consent_snapshots_no_truncate BEFORE TRUNCATE ON consent_snapshots
                FOR EACH STATEMENT EXECUTE FUNCTION consent_insert_only();
            CREATE TRIGGER consent_files_no_update_delete BEFORE UPDATE OR DELETE ON consent_files
                FOR EACH ROW EXECUTE FUNCTION consent_insert_only();
            CREATE TRIGGER consent_files_no_truncate BEFORE TRUNCATE ON consent_files
                FOR EACH STATEMENT EXECUTE FUNCTION consent_insert_only();
            CREATE TRIGGER consent_events_no_update_delete BEFORE UPDATE OR DELETE ON consent_events
                FOR EACH ROW EXECUTE FUNCTION consent_insert_only();
            CREATE TRIGGER consent_events_no_truncate BEFORE TRUNCATE ON consent_events
                FOR EACH STATEMENT EXECUTE FUNCTION consent_insert_only();

            -- Signatories: each drawing column takes a file of its own kind, and nothing changes once the consent is
            -- signed. Before that, sending a consent back to draft may discard them (§6.5).
            CREATE OR REPLACE FUNCTION consent_signatories_guard() RETURNS trigger AS $$
            DECLARE
                consent uuid := CASE WHEN TG_OP = 'DELETE' THEN OLD.consent_id ELSE NEW.consent_id END;
            BEGIN
                IF EXISTS (SELECT 1 FROM consent_records c WHERE c.id = consent AND c.signed_at IS NOT NULL)
                    OR (TG_OP = 'UPDATE' AND EXISTS (SELECT 1 FROM consent_records c WHERE c.id = OLD.consent_id AND c.signed_at IS NOT NULL)) THEN
                    RAISE EXCEPTION 'consent_signatories: a signed consent is immutable' USING ERRCODE = 'insufficient_privilege';
                END IF;
                IF TG_OP = 'DELETE' THEN
                    RETURN OLD;
                END IF;
                IF (NEW.signature_file_id IS NOT NULL AND NOT EXISTS (
                        SELECT 1 FROM consent_files f WHERE f.id = NEW.signature_file_id AND f.kind = 'signature'))
                    OR (NEW.fingerprint_file_id IS NOT NULL AND NOT EXISTS (
                        SELECT 1 FROM consent_files f WHERE f.id = NEW.fingerprint_file_id AND f.kind = 'fingerprint')) THEN
                    RAISE EXCEPTION 'consent_signatories: a drawing column needs a file of its own kind' USING ERRCODE = 'check_violation';
                END IF;
                RETURN NEW;
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER consent_signatories_rules BEFORE INSERT OR UPDATE OR DELETE ON consent_signatories
                FOR EACH ROW EXECUTE FUNCTION consent_signatories_guard();
            CREATE TRIGGER consent_signatories_no_truncate BEFORE TRUNCATE ON consent_signatories
                FOR EACH STATEMENT EXECUTE FUNCTION consent_insert_only();
        SQL);
    }

    public function down(): void
    {
        DB::unprepared(<<<'SQL'
            DROP TRIGGER IF EXISTS consent_signatories_no_truncate ON consent_signatories;
            DROP TRIGGER IF EXISTS consent_signatories_rules ON consent_signatories;
            DROP TRIGGER IF EXISTS consent_events_no_truncate ON consent_events;
            DROP TRIGGER IF EXISTS consent_events_no_update_delete ON consent_events;
            DROP TRIGGER IF EXISTS consent_files_no_truncate ON consent_files;
            DROP TRIGGER IF EXISTS consent_files_no_update_delete ON consent_files;
            DROP TRIGGER IF EXISTS consent_snapshots_no_truncate ON consent_snapshots;
            DROP TRIGGER IF EXISTS consent_snapshots_no_update_delete ON consent_snapshots;
            DROP TRIGGER IF EXISTS consent_records_ga_parent_kind ON consent_records;
            DROP TRIGGER IF EXISTS consent_records_ga_parent ON consent_records;
            DROP TRIGGER IF EXISTS consent_records_no_change_after_signing ON consent_records;
            DROP TRIGGER IF EXISTS consent_records_signed_signatory ON consent_records;
            DROP FUNCTION IF EXISTS consent_signatories_guard();
            DROP FUNCTION IF EXISTS consent_insert_only();
            DROP FUNCTION IF EXISTS consent_records_keep_ga_parent();
            DROP FUNCTION IF EXISTS consent_records_ga_link();
            DROP FUNCTION IF EXISTS consent_records_immutable();
            DROP FUNCTION IF EXISTS consent_records_require_signatory();
            DROP INDEX IF EXISTS consent_files_drawing_unique;
            ALTER TABLE consent_records DROP CONSTRAINT IF EXISTS consent_records_signed_at_check;
            ALTER TABLE consent_records DROP CONSTRAINT IF EXISTS consent_records_signed_check;
        SQL);
    }
};
