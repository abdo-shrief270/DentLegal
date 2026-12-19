<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/**
 * docs/dental-consent-api.md §9.1 (revised brief, 19 Dec 2026): no fingerprint, anywhere. Drops the status, the file
 * kind, the signatory column with its foreign key, and every database rule that mentioned them. No production data
 * exists, so nothing is migrated. The two earlier migrations that created these stay as they were.
 */
return new class extends Migration
{
    public function up(): void
    {
        DB::unprepared(<<<'SQL'
            ALTER TABLE consent_records DROP CONSTRAINT consent_records_status_check;
            ALTER TABLE consent_records ADD CONSTRAINT consent_records_status_check CHECK (status IN (
                'draft','awaiting_patient_review','awaiting_signature','awaiting_doctor_finalization',
                'declined','signed','withdrawn','superseded'));

            DROP INDEX consent_files_drawing_unique;
            ALTER TABLE consent_files DROP CONSTRAINT consent_files_kind_check;
            ALTER TABLE consent_files ADD CONSTRAINT consent_files_kind_check CHECK (kind IN (
                'final_pdf','signature','json_export','logo','logo_snapshot','exam_sheet'));
            -- No reuse of drawings: the same signature image can't be stored twice.
            CREATE UNIQUE INDEX consent_files_drawing_unique ON consent_files (kind, sha256) WHERE kind = 'signature';

            -- The rules that read the dropped column are replaced before it goes.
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

            ALTER TABLE consent_signatories DROP CONSTRAINT consent_signatories_fingerprint_file_id_consent_id_foreign;
            ALTER TABLE consent_signatories DROP COLUMN fingerprint_file_id;
        SQL);
    }

    public function down(): void
    {
        DB::unprepared(<<<'SQL'
            ALTER TABLE consent_signatories ADD COLUMN fingerprint_file_id uuid NULL;
            ALTER TABLE consent_signatories ADD CONSTRAINT consent_signatories_fingerprint_file_id_consent_id_foreign
                FOREIGN KEY (fingerprint_file_id, consent_id) REFERENCES consent_files (id, consent_id) ON DELETE RESTRICT;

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

            DROP INDEX consent_files_drawing_unique;
            ALTER TABLE consent_files DROP CONSTRAINT consent_files_kind_check;
            ALTER TABLE consent_files ADD CONSTRAINT consent_files_kind_check CHECK (kind IN (
                'final_pdf','signature','fingerprint','json_export','logo','logo_snapshot','exam_sheet'));
            CREATE UNIQUE INDEX consent_files_drawing_unique ON consent_files (kind, sha256) WHERE kind IN ('signature','fingerprint');

            ALTER TABLE consent_records DROP CONSTRAINT consent_records_status_check;
            ALTER TABLE consent_records ADD CONSTRAINT consent_records_status_check CHECK (status IN (
                'draft','awaiting_patient_review','awaiting_fingerprint','awaiting_signature','awaiting_doctor_finalization',
                'declined','signed','withdrawn','superseded'));
        SQL);
    }
};
