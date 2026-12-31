<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * The revised brief (docs/dental-consent-api.md §9.2–§9.6, CR-1):
 *
 * - `patient_identifiers.type` takes `mobile` (encrypted value, keyed hash, last four digits; not unique: family
 *   members may share one number).
 * - `patients`: who the mobile belongs to (`mobile_owner`), and an age only as written or typed: encrypted, with a
 *   keyed hash for the exact `?age=` filter and the time it was recorded. Never computed from a birth date.
 * - `ocr_jobs.corrected_fields` takes the five field names.
 * - The examination sheet is kept with the patient (`consent_files.patient_id`) and the consent
 *   (`consent_records.exam_sheet_file_id`). Setting `patient_id` once on an `exam_sheet` row is the only update the
 *   insert-only rule allows on `consent_files`.
 * - `consent_records.identity_document_checked_by/at`: staff looked at an identity document (never a government check).
 * - `clinics.timezone`: the IANA zone event times are shown in.
 */
return new class extends Migration
{
    public function up(): void
    {
        DB::statement('ALTER TABLE patient_identifiers DROP CONSTRAINT patient_identifiers_type_check');
        DB::statement("ALTER TABLE patient_identifiers ADD CONSTRAINT patient_identifiers_type_check CHECK (type IN ('national_id','medical_file_no','mobile'))");

        Schema::table('patients', function (Blueprint $table): void {
            $table->string('mobile_owner', 8)->default('patient');
            $table->text('age')->nullable(); // encrypted (application level)
            $table->char('age_hash', 64)->nullable(); // keyed hash, for the exact filter only
            $table->timestamp('age_recorded_at')->nullable();
            $table->index(['doctor_id', 'clinic_id', 'age_hash']);
        });
        DB::statement("ALTER TABLE patients ADD CONSTRAINT patients_mobile_owner_check CHECK (mobile_owner IN ('patient','guardian'))");
        DB::statement('ALTER TABLE patients ADD CONSTRAINT patients_age_check CHECK ((age IS NULL) = (age_hash IS NULL) AND (age IS NULL) = (age_recorded_at IS NULL))');

        DB::statement('ALTER TABLE ocr_jobs DROP CONSTRAINT ocr_jobs_corrected_check');
        DB::statement("ALTER TABLE ocr_jobs ADD CONSTRAINT ocr_jobs_corrected_check CHECK (corrected_fields <@ ARRAY['full_name','national_id','mobile','age','medical_file_no']::text[])");

        Schema::table('consent_files', function (Blueprint $table): void {
            $table->foreignUuid('patient_id')->nullable()->constrained('patients')->restrictOnDelete();
            $table->index(['patient_id', 'kind', 'created_at']);
        });
        DB::statement("ALTER TABLE consent_files ADD CONSTRAINT consent_files_patient_check CHECK (patient_id IS NULL OR kind = 'exam_sheet')");

        Schema::table('consent_records', function (Blueprint $table): void {
            $table->foreignUuid('exam_sheet_file_id')->nullable()->constrained('consent_files')->restrictOnDelete();
            $table->foreignUuid('identity_document_checked_by')->nullable()->constrained('users')->restrictOnDelete();
            $table->timestamp('identity_document_checked_at')->nullable();
        });

        Schema::table('clinics', function (Blueprint $table): void {
            $table->string('timezone', 64)->default('Asia/Riyadh');
        });

        $this->insertOnlyRule(allowExamSheetLink: true);
    }

    public function down(): void
    {
        $this->insertOnlyRule(allowExamSheetLink: false);
        Schema::table('clinics', function (Blueprint $table): void {
            $table->dropColumn('timezone');
        });
        Schema::table('consent_records', function (Blueprint $table): void {
            $table->dropConstrainedForeignId('exam_sheet_file_id');
            $table->dropConstrainedForeignId('identity_document_checked_by');
            $table->dropColumn('identity_document_checked_at');
        });
        DB::statement('ALTER TABLE consent_files DROP CONSTRAINT consent_files_patient_check');
        Schema::table('consent_files', function (Blueprint $table): void {
            $table->dropIndex(['patient_id', 'kind', 'created_at']);
            $table->dropConstrainedForeignId('patient_id');
        });
        DB::statement('ALTER TABLE ocr_jobs DROP CONSTRAINT ocr_jobs_corrected_check');
        DB::statement("UPDATE ocr_jobs SET corrected_fields = ARRAY(SELECT unnest(corrected_fields) INTERSECT SELECT unnest(ARRAY['full_name','national_id','medical_file_no']))");
        DB::statement("ALTER TABLE ocr_jobs ADD CONSTRAINT ocr_jobs_corrected_check CHECK (corrected_fields <@ ARRAY['full_name','national_id','medical_file_no']::text[])");
        DB::statement('ALTER TABLE patients DROP CONSTRAINT patients_age_check');
        DB::statement('ALTER TABLE patients DROP CONSTRAINT patients_mobile_owner_check');
        Schema::table('patients', function (Blueprint $table): void {
            $table->dropIndex(['doctor_id', 'clinic_id', 'age_hash']);
            $table->dropColumn(['mobile_owner', 'age', 'age_hash', 'age_recorded_at']);
        });
        DB::statement("DELETE FROM patient_identifiers WHERE type = 'mobile'");
        DB::statement('ALTER TABLE patient_identifiers DROP CONSTRAINT patient_identifiers_type_check');
        DB::statement("ALTER TABLE patient_identifiers ADD CONSTRAINT patient_identifiers_type_check CHECK (type IN ('national_id','medical_file_no'))");
    }

    /**
     * The insert-only rule of consent_snapshots, consent_files and consent_events. Besides deleting an examination
     * sheet, it may let an `exam_sheet` row get its patient once, with nothing else changed.
     */
    private function insertOnlyRule(bool $allowExamSheetLink): void
    {
        $link = $allowExamSheetLink ? <<<'SQL'
                IF TG_TABLE_NAME = 'consent_files' AND TG_OP = 'UPDATE' THEN
                    IF OLD.kind = 'exam_sheet' AND OLD.patient_id IS NULL AND NEW.patient_id IS NOT NULL
                        AND to_jsonb(NEW) - 'patient_id' = to_jsonb(OLD) - 'patient_id' THEN
                        RETURN NEW;
                    END IF;
                END IF;
            SQL : '';

        DB::unprepared(<<<SQL
            CREATE OR REPLACE FUNCTION consent_insert_only() RETURNS trigger AS \$\$
            BEGIN
                -- The examination-sheet image is not evidence and may be removed (§7, §9.4).
                IF TG_TABLE_NAME = 'consent_files' AND TG_OP = 'DELETE' THEN
                    IF OLD.kind = 'exam_sheet' THEN
                        RETURN OLD;
                    END IF;
                END IF;
            {$link}
                RAISE EXCEPTION '% is insert-only', TG_TABLE_NAME USING ERRCODE = 'insufficient_privilege';
            END;
            \$\$ LANGUAGE plpgsql;
        SQL);
    }
};
