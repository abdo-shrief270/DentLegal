<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/**
 * docs/dental-consent-api.md §12.3 and §12.4 (phase 5): withdrawal, addendum and corrected consents, and search.
 *
 * - Template kinds `withdrawal` and `addendum`: the body of a record that hangs off a signed consent. The server picks
 *   them, so, like modules, they are never selectable.
 * - A withdrawal or addendum hangs off a treatment, general or GA record (the existing foreign key keeps it in the
 *   parent's episode); a corrected consent supersedes a treatment or general record of the same patient, doctor and
 *   clinic. At most one open withdrawal per parent and one open correction per record: a declined one no longer
 *   counts, a signed one has already moved its parent on. The application checks the same under a row lock and
 *   answers 409; these indexes are the backstop.
 * - Indexes for the search filters: children by parent, the signed-at sort, procedures by procedure.
 */
return new class extends Migration
{
    public function up(): void
    {
        DB::unprepared(<<<'SQL'
            ALTER TABLE consent_templates DROP CONSTRAINT consent_templates_kind_check;
            ALTER TABLE consent_templates ADD CONSTRAINT consent_templates_kind_check
                CHECK (kind IN ('procedure','general','ga','module','withdrawal','addendum'));
            ALTER TABLE consent_templates DROP CONSTRAINT consent_templates_module_check;
            ALTER TABLE consent_templates ADD CONSTRAINT consent_templates_module_check
                CHECK (kind NOT IN ('module','withdrawal','addendum') OR selectable = false);

            CREATE OR REPLACE FUNCTION consent_records_linked_parent() RETURNS trigger AS $$
            BEGIN
                IF NEW.kind IN ('withdrawal','addendum') AND (NEW.parent_id IS NULL OR NOT EXISTS (
                    SELECT 1 FROM consent_records p
                    WHERE p.id = NEW.parent_id AND p.kind IN ('treatment','general','ga') AND p.episode_id = NEW.episode_id
                )) THEN
                    RAISE EXCEPTION 'consent_records: a withdrawal or addendum needs a treatment, general or GA consent of the same episode as its parent'
                        USING ERRCODE = 'check_violation';
                END IF;
                IF NEW.supersedes_id IS NOT NULL AND (NEW.kind NOT IN ('treatment','general') OR NOT EXISTS (
                    SELECT 1 FROM consent_records p
                    WHERE p.id = NEW.supersedes_id AND p.kind IN ('treatment','general') AND p.id <> NEW.id
                        AND p.patient_id = NEW.patient_id AND p.doctor_id = NEW.doctor_id AND p.clinic_id = NEW.clinic_id
                )) THEN
                    RAISE EXCEPTION 'consent_records: a corrected consent supersedes a treatment or general consent of the same patient, doctor and clinic'
                        USING ERRCODE = 'check_violation';
                END IF;
                RETURN NEW;
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER consent_records_linked_parent BEFORE INSERT OR UPDATE OF kind, parent_id, supersedes_id, episode_id ON consent_records
                FOR EACH ROW WHEN (NEW.kind IN ('withdrawal','addendum') OR NEW.supersedes_id IS NOT NULL)
                EXECUTE FUNCTION consent_records_linked_parent();

            CREATE UNIQUE INDEX consent_records_one_open_withdrawal ON consent_records (parent_id)
                WHERE kind = 'withdrawal' AND status <> 'declined';
            CREATE UNIQUE INDEX consent_records_one_open_correction ON consent_records (supersedes_id)
                WHERE supersedes_id IS NOT NULL AND status <> 'declined';

            CREATE INDEX consent_records_parent_id_index ON consent_records (parent_id) WHERE parent_id IS NOT NULL;
            CREATE INDEX consent_records_scope_created_index ON consent_records (doctor_id, clinic_id, created_at DESC, id DESC);
            CREATE INDEX consent_records_scope_signed_index ON consent_records (doctor_id, clinic_id, signed_at DESC, id DESC)
                WHERE signed_at IS NOT NULL;
            CREATE INDEX consent_records_number_prefix_index ON consent_records (number varchar_pattern_ops);
            CREATE INDEX consent_procedures_procedure_consent_index ON consent_procedures (procedure_id, consent_id);
        SQL);
    }

    public function down(): void
    {
        DB::unprepared(<<<'SQL'
            DROP INDEX consent_procedures_procedure_consent_index;
            DROP INDEX consent_records_number_prefix_index;
            DROP INDEX consent_records_scope_signed_index;
            DROP INDEX consent_records_scope_created_index;
            DROP INDEX consent_records_parent_id_index;
            DROP INDEX consent_records_one_open_correction;
            DROP INDEX consent_records_one_open_withdrawal;
            DROP TRIGGER consent_records_linked_parent ON consent_records;
            DROP FUNCTION consent_records_linked_parent();

            ALTER TABLE consent_templates DROP CONSTRAINT consent_templates_module_check;
            ALTER TABLE consent_templates ADD CONSTRAINT consent_templates_module_check CHECK (kind <> 'module' OR selectable = false);
            ALTER TABLE consent_templates DROP CONSTRAINT consent_templates_kind_check;
            ALTER TABLE consent_templates ADD CONSTRAINT consent_templates_kind_check CHECK (kind IN ('procedure','general','ga','module'));
        SQL);
    }
};
