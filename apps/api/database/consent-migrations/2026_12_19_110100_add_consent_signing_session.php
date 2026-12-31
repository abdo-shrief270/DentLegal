<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * The patient signing session (docs/dental-consent-api.md §11). The signatory row of `consent_signatories` carries the
 * session: who signs (name and ID number encrypted by the application), when the text was read to the end, when the
 * signature was drawn, and the confirmation (the exact revision and the SHA-256 of the document the patient saw).
 *
 * - One signing party per consent (patient, guardian or representative): a partial unique index.
 * - The confirmation is all or nothing, and a decline reason is one of the contract's codes.
 * - `signature_sha256` stays when the temporary file goes (decline, send-back, and after the PDF in phase 5), and the
 *   signatory's file must carry that hash.
 * - `consent_signature_hashes`: the SHA-256 of every signature image ever accepted, insert-only and linked to nothing,
 *   so an image equal to any earlier signature is refused even after its file was deleted.
 * - A temporary signature file may be deleted (the insert-only trigger now lets kind `signature` go, like the
 *   examination sheet); a signatory still pointing at it keeps it through the foreign key.
 * - A signed record needs a confirmed patient, guardian or representative signatory. After signing, the only change a
 *   signatory accepts is dropping its signature file (phase 5 deletes it once the PDF is stored and verified).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('consent_signatories', function (Blueprint $table): void {
            $table->timestamp('review_completed_at')->nullable();
            $table->char('signature_sha256', 64)->nullable();
            $table->timestamp('signature_captured_at')->nullable();
            $table->timestamp('confirmed_at')->nullable();
            $table->unsignedSmallInteger('confirmed_revision_no')->nullable();
            $table->char('document_sha256', 64)->nullable();
            $table->string('decline_reason', 16)->nullable();
        });
        DB::unprepared(<<<'SQL'
            ALTER TABLE consent_signatories ADD CONSTRAINT consent_signatories_decline_reason_check
                CHECK (decline_reason IS NULL OR decline_reason IN ('not_ready','wants_time','other'));
            ALTER TABLE consent_signatories ADD CONSTRAINT consent_signatories_confirmed_check CHECK (
                confirmed_at IS NULL OR (review_completed_at IS NOT NULL AND signature_captured_at IS NOT NULL
                    AND signature_sha256 IS NOT NULL AND confirmed_revision_no IS NOT NULL AND document_sha256 IS NOT NULL));
            ALTER TABLE consent_signatories ADD CONSTRAINT consent_signatories_signature_hash_check
                CHECK (signature_file_id IS NULL OR signature_sha256 IS NOT NULL);
            CREATE UNIQUE INDEX consent_signatories_one_signing_party ON consent_signatories (consent_id) WHERE role <> 'doctor';

            CREATE TABLE consent_signature_hashes (
                sha256 char(64) PRIMARY KEY,
                created_at timestamp(0) without time zone NOT NULL DEFAULT CURRENT_TIMESTAMP
            );
            CREATE TRIGGER consent_signature_hashes_no_update_delete BEFORE UPDATE OR DELETE ON consent_signature_hashes
                FOR EACH ROW EXECUTE FUNCTION consent_insert_only();
            CREATE TRIGGER consent_signature_hashes_no_truncate BEFORE TRUNCATE ON consent_signature_hashes
                FOR EACH STATEMENT EXECUTE FUNCTION consent_insert_only();

            CREATE OR REPLACE FUNCTION consent_insert_only() RETURNS trigger AS $$
            BEGIN
                -- Not evidence, so they may go: the examination-sheet image, and the temporary signature (§11).
                IF TG_TABLE_NAME = 'consent_files' AND TG_OP = 'DELETE' THEN
                    IF OLD.kind IN ('exam_sheet','signature') THEN
                        RETURN OLD;
                    END IF;
                END IF;
                RAISE EXCEPTION '% is insert-only', TG_TABLE_NAME USING ERRCODE = 'insufficient_privilege';
            END;
            $$ LANGUAGE plpgsql;

            CREATE OR REPLACE FUNCTION consent_records_require_signatory() RETURNS trigger AS $$
            BEGIN
                IF NOT EXISTS (
                    SELECT 1 FROM consent_signatories s
                    WHERE s.consent_id = NEW.id AND s.role IN ('patient','guardian','representative') AND s.confirmed_at IS NOT NULL
                ) THEN
                    RAISE EXCEPTION 'consent_records: a signed consent needs a confirmed patient, guardian or representative signature'
                        USING ERRCODE = 'check_violation';
                END IF;
                RETURN NULL;
            END;
            $$ LANGUAGE plpgsql;

            CREATE OR REPLACE FUNCTION consent_signatories_guard() RETURNS trigger AS $$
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
                    RAISE EXCEPTION 'consent_signatories: a signed consent is immutable' USING ERRCODE = 'insufficient_privilege';
                END IF;
                IF TG_OP = 'DELETE' THEN
                    RETURN OLD;
                END IF;
                IF NEW.signature_file_id IS NOT NULL AND NOT EXISTS (
                        SELECT 1 FROM consent_files f
                        WHERE f.id = NEW.signature_file_id AND f.kind = 'signature' AND f.sha256 = NEW.signature_sha256) THEN
                    RAISE EXCEPTION 'consent_signatories: a drawing column needs a file of its own kind with the same hash' USING ERRCODE = 'check_violation';
                END IF;
                RETURN NEW;
            END;
            $$ LANGUAGE plpgsql;
        SQL);
    }

    public function down(): void
    {
        DB::unprepared(<<<'SQL'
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
                IF NEW.signature_file_id IS NOT NULL AND NOT EXISTS (
                        SELECT 1 FROM consent_files f WHERE f.id = NEW.signature_file_id AND f.kind = 'signature') THEN
                    RAISE EXCEPTION 'consent_signatories: a drawing column needs a file of its own kind' USING ERRCODE = 'check_violation';
                END IF;
                RETURN NEW;
            END;
            $$ LANGUAGE plpgsql;

            CREATE OR REPLACE FUNCTION consent_records_require_signatory() RETURNS trigger AS $$
            BEGIN
                IF NOT EXISTS (
                    SELECT 1 FROM consent_signatories s
                    WHERE s.consent_id = NEW.id AND s.role IN ('patient','guardian') AND s.signature_file_id IS NOT NULL
                ) THEN
                    RAISE EXCEPTION 'consent_records: a signed consent needs a patient or guardian signature'
                        USING ERRCODE = 'check_violation';
                END IF;
                RETURN NULL;
            END;
            $$ LANGUAGE plpgsql;

            CREATE OR REPLACE FUNCTION consent_insert_only() RETURNS trigger AS $$
            BEGIN
                IF TG_TABLE_NAME = 'consent_files' AND TG_OP = 'DELETE' THEN
                    IF OLD.kind = 'exam_sheet' THEN
                        RETURN OLD;
                    END IF;
                END IF;
                RAISE EXCEPTION '% is insert-only', TG_TABLE_NAME USING ERRCODE = 'insufficient_privilege';
            END;
            $$ LANGUAGE plpgsql;

            DROP TABLE consent_signature_hashes;
            DROP INDEX consent_signatories_one_signing_party;
            ALTER TABLE consent_signatories DROP CONSTRAINT consent_signatories_signature_hash_check;
            ALTER TABLE consent_signatories DROP CONSTRAINT consent_signatories_confirmed_check;
            ALTER TABLE consent_signatories DROP CONSTRAINT consent_signatories_decline_reason_check;
        SQL);
        Schema::table('consent_signatories', function (Blueprint $table): void {
            $table->dropColumn([
                'review_completed_at', 'signature_sha256', 'signature_captured_at', 'confirmed_at', 'confirmed_revision_no',
                'document_sha256', 'decline_reason',
            ]);
        });
    }
};
