<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Dental Consent: episodes, consent records and their evidence (DENTAL_CONSENT_PLAN.md §4.2). Named consent_* because
 * `consents` (terms acceptance) and `documents` (case files) belong to other features.
 */
return new class extends Migration
{
    public function up(): void
    {
        // Groups a treatment consent with its general-anaesthesia consent.
        Schema::create('treatment_episodes', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->uuid('doctor_id');
            $table->uuid('clinic_id');
            $table->uuid('patient_id');
            $table->boolean('ga_planned')->default(false);
            $table->timestamps();
            $table->foreign(['patient_id', 'doctor_id', 'clinic_id'])->references(['id', 'doctor_id', 'clinic_id'])->on('patients')->restrictOnDelete();
            $table->unique(['id', 'patient_id', 'doctor_id', 'clinic_id']);
            $table->index('patient_id');
        });

        Schema::create('consent_records', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('number', 24)->unique(); // DC-2026-000123, GA: …-GA
            $table->uuid('episode_id');
            $table->string('kind', 12);
            $table->uuid('parent_id')->nullable();
            $table->uuid('supersedes_id')->nullable();
            $table->uuid('doctor_id');
            $table->uuid('clinic_id');
            $table->uuid('patient_id');
            $table->foreignUuid('specialty_id')->nullable()->constrained('dental_specialties')->restrictOnDelete();
            $table->string('status', 32)->default('draft');
            $table->boolean('local_anaesthesia')->default(false);
            $table->boolean('radiography')->default(false);
            $table->string('language_layout', 16)->default('side_by_side');
            $table->string('identity_source', 8)->nullable();
            $table->foreignUuid('identity_confirmed_by')->nullable()->constrained('users')->restrictOnDelete();
            $table->timestamp('identity_confirmed_at')->nullable();
            $table->timestamp('patient_ack_at')->nullable();
            $table->foreignUuid('created_by')->constrained('users')->restrictOnDelete();
            $table->foreignUuid('finalized_by')->nullable()->constrained('users')->restrictOnDelete();
            $table->timestamp('signed_at')->nullable();
            $table->uuid('pdf_file_id')->nullable(); // → consent_files, added with that table
            $table->char('pdf_sha256', 64)->nullable();
            $table->string('verification_code', 32)->nullable()->unique();
            $table->timestamp('declined_at')->nullable();
            $table->timestamp('withdrawn_at')->nullable();
            $table->timestamp('superseded_at')->nullable();
            $table->timestamps();
            // No cross-doctor links: the patient and the episode must belong to the same doctor and clinic.
            $table->foreign(['patient_id', 'doctor_id', 'clinic_id'])->references(['id', 'doctor_id', 'clinic_id'])->on('patients')->restrictOnDelete();
            $table->foreign(['episode_id', 'patient_id', 'doctor_id', 'clinic_id'])->references(['id', 'patient_id', 'doctor_id', 'clinic_id'])->on('treatment_episodes')->restrictOnDelete();
            $table->unique(['id', 'episode_id']);
            $table->index(['doctor_id', 'clinic_id', 'status', 'created_at']);
            $table->index('patient_id');
            $table->index('episode_id');
        });
        Schema::table('consent_records', function (Blueprint $table): void {
            // A linked record (GA, withdrawal, addendum) stays in its parent's episode.
            $table->foreign(['parent_id', 'episode_id'])->references(['id', 'episode_id'])->on('consent_records')->restrictOnDelete();
            $table->foreign('supersedes_id')->references('id')->on('consent_records')->restrictOnDelete();
        });
        DB::statement("ALTER TABLE consent_records ADD CONSTRAINT consent_records_kind_check CHECK (kind IN ('treatment','general','ga','withdrawal','addendum'))");
        DB::statement("ALTER TABLE consent_records ADD CONSTRAINT consent_records_status_check CHECK (status IN (
            'draft','awaiting_patient_review','awaiting_fingerprint','awaiting_signature','awaiting_doctor_finalization',
            'declined','signed','withdrawn','superseded'))");
        DB::statement("ALTER TABLE consent_records ADD CONSTRAINT consent_records_layout_check CHECK (language_layout IN ('side_by_side','sequential'))");
        DB::statement("ALTER TABLE consent_records ADD CONSTRAINT consent_records_identity_check CHECK (identity_source IS NULL OR identity_source IN ('ocr','manual'))");

        // Every stored object: PDFs, drawings, exports, logos. Bytes live in the vault; rows are insert-only.
        Schema::create('consent_files', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('consent_id')->nullable()->constrained('consent_records')->restrictOnDelete(); // null for logos and sheets
            $table->foreignUuid('clinic_id')->constrained('clinics')->restrictOnDelete();
            $table->string('kind', 16);
            $table->string('storage_key', 200);
            $table->text('wrapped_key'); // per-file data key, encrypted with the master key
            $table->string('mime', 40);
            $table->unsignedInteger('size_bytes');
            $table->char('sha256', 64);
            $table->foreignUuid('created_by')->constrained('users')->restrictOnDelete();
            $table->timestamp('created_at')->useCurrent();
            $table->unique(['id', 'consent_id']);
            $table->index(['consent_id', 'kind']);
            $table->index(['clinic_id', 'kind']);
        });
        DB::statement("ALTER TABLE consent_files ADD CONSTRAINT consent_files_kind_check CHECK (kind IN (
            'final_pdf','signature','fingerprint','json_export','logo','logo_snapshot','exam_sheet'))");
        Schema::table('consent_records', function (Blueprint $table): void {
            $table->foreign(['pdf_file_id', 'id'])->references(['id', 'consent_id'])->on('consent_files')->restrictOnDelete();
        });

        Schema::create('clinic_logos', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('clinic_id')->constrained('clinics')->cascadeOnDelete();
            $table->foreignUuid('file_id')->constrained('consent_files')->restrictOnDelete();
            $table->unsignedSmallInteger('width_px');
            $table->unsignedSmallInteger('height_px');
            $table->string('original_mime', 40);
            $table->foreignUuid('uploaded_by')->constrained('users')->restrictOnDelete();
            $table->timestamp('created_at')->useCurrent();
            $table->index('clinic_id');
        });
        Schema::table('clinics', function (Blueprint $table): void {
            $table->foreign('active_logo_id')->references('id')->on('clinic_logos')->nullOnDelete();
        });

        // Confidences and which fields were corrected; the values read from the sheet are never stored here.
        Schema::create('ocr_jobs', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('clinic_id')->constrained('clinics')->restrictOnDelete();
            $table->foreignUuid('doctor_id')->constrained('users')->restrictOnDelete();
            $table->foreignUuid('created_by')->constrained('users')->restrictOnDelete();
            $table->string('status', 12)->default('pending');
            $table->jsonb('field_confidences')->nullable();
            $table->foreignUuid('image_file_id')->nullable()->constrained('consent_files')->nullOnDelete();
            $table->timestamp('completed_at')->nullable();
            $table->timestamps();
            $table->index(['doctor_id', 'clinic_id', 'created_at']);
        });
        DB::statement("ALTER TABLE ocr_jobs ADD COLUMN corrected_fields text[] NOT NULL DEFAULT '{}'");
        DB::statement("ALTER TABLE ocr_jobs ADD CONSTRAINT ocr_jobs_status_check CHECK (status IN ('pending','processing','completed','failed'))");
        DB::statement("ALTER TABLE ocr_jobs ADD CONSTRAINT ocr_jobs_corrected_check CHECK (corrected_fields <@ ARRAY['full_name','national_id','medical_file_no']::text[])");

        Schema::create('consent_procedures', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('consent_id')->constrained('consent_records')->cascadeOnDelete();
            $table->foreignUuid('procedure_id')->constrained('procedures')->restrictOnDelete();
            $table->foreignUuid('template_version_id')->constrained('template_versions')->restrictOnDelete();
            $table->unsignedSmallInteger('ordinal');
            $table->timestamps();
            $table->unique(['consent_id', 'ordinal']);
            $table->index('procedure_id');
        });

        // Numbered revisions of one consent's text. The master template is never written to.
        Schema::create('consent_customizations', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('consent_id')->constrained('consent_records')->cascadeOnDelete();
            $table->unsignedSmallInteger('revision_no');
            $table->string('mode', 16);
            $table->foreignUuid('author_id')->constrained('users')->restrictOnDelete();
            $table->jsonb('content'); // the full section list of this revision
            $table->boolean('is_current')->default(true);
            $table->timestamp('created_at')->useCurrent();
            $table->unique(['consent_id', 'revision_no']);
        });
        DB::statement("ALTER TABLE consent_customizations ADD CONSTRAINT consent_customizations_mode_check CHECK (mode IN ('additional_text','advanced','saved_version'))");
        DB::statement('CREATE UNIQUE INDEX consent_customizations_one_current ON consent_customizations (consent_id) WHERE is_current');

        Schema::create('consent_content_changes', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('customization_id')->constrained('consent_customizations')->cascadeOnDelete();
            $table->string('section_ref', 80);
            $table->string('lang', 2);
            $table->string('change_type', 8);
            $table->text('original_text')->nullable();
            $table->text('new_text')->nullable();
            $table->string('reason', 500)->nullable();
            $table->boolean('review_flag')->default(false);
            $table->timestamp('created_at')->useCurrent();
            $table->index('customization_id');
        });
        DB::statement("ALTER TABLE consent_content_changes ADD CONSTRAINT consent_content_changes_lang_check CHECK (lang IN ('ar','en'))");
        DB::statement("ALTER TABLE consent_content_changes ADD CONSTRAINT consent_content_changes_type_check CHECK (change_type IN ('added','modified','removed'))");

        Schema::create('consent_signatories', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('consent_id')->constrained('consent_records')->cascadeOnDelete();
            $table->string('role', 16);
            $table->text('full_name'); // encrypted (application level)
            $table->string('relation', 80)->nullable();
            $table->text('id_number')->nullable(); // encrypted (application level)
            $table->uuid('signature_file_id')->nullable();
            $table->uuid('fingerprint_file_id')->nullable();
            $table->timestamp('signed_at')->nullable();
            $table->timestamps();
            $table->unique(['consent_id', 'role']);
            // A signatory can only point at files of its own consent, so a drawing can't be attached to another one.
            $table->foreign(['signature_file_id', 'consent_id'])->references(['id', 'consent_id'])->on('consent_files')->restrictOnDelete();
            $table->foreign(['fingerprint_file_id', 'consent_id'])->references(['id', 'consent_id'])->on('consent_files')->restrictOnDelete();
        });
        DB::statement("ALTER TABLE consent_signatories ADD CONSTRAINT consent_signatories_role_check CHECK (role IN ('patient','guardian','representative','doctor'))");

        // Written once at finalisation: the final text, the doctor, the clinic and the logo as they were.
        Schema::create('consent_snapshots', function (Blueprint $table): void {
            $table->foreignUuid('consent_id')->primary()->constrained('consent_records')->restrictOnDelete();
            $table->jsonb('content');
            $table->jsonb('doctor');
            $table->jsonb('clinic');
            $table->uuid('logo_file_id')->nullable();
            $table->jsonb('template_versions');
            $table->timestamp('created_at')->useCurrent();
            $table->foreign(['logo_file_id', 'consent_id'])->references(['id', 'consent_id'])->on('consent_files')->restrictOnDelete();
        });

        // Per-consent event chain: each row's hash covers the previous row's hash (§8.6).
        Schema::create('consent_events', function (Blueprint $table): void {
            $table->id();
            $table->foreignUuid('consent_id')->constrained('consent_records')->restrictOnDelete();
            $table->timestampTz('occurred_at')->useCurrent();
            $table->foreignUuid('actor_id')->nullable()->constrained('users')->restrictOnDelete();
            $table->string('actor_role', 16)->nullable();
            $table->string('event', 48);
            $table->jsonb('metadata')->default('{}'); // ids, counts and states only, never content
            $table->char('prev_hash', 64)->nullable();
            $table->char('hash', 64);
            $table->index(['consent_id', 'id']);
        });

        // Empty until a certified signature provider exists (§8.7).
        Schema::create('digital_signature_records', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('consent_id')->constrained('consent_records')->restrictOnDelete();
            $table->string('provider', 40);
            $table->string('status', 24);
            $table->string('reference', 200)->nullable();
            $table->jsonb('certificate_info')->nullable();
            $table->timestamp('created_at')->useCurrent();
            $table->index('consent_id');
        });

        // A doctor's suggestion for the central library: section text only, never patient data.
        Schema::create('template_change_proposals', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('consent_id')->nullable()->constrained('consent_records')->nullOnDelete();
            $table->foreignUuid('template_id')->constrained('consent_templates')->restrictOnDelete();
            $table->foreignUuid('section_id')->nullable()->constrained('template_sections')->nullOnDelete();
            $table->string('lang', 2);
            $table->text('proposed_text');
            $table->string('reason', 500)->nullable();
            $table->foreignUuid('proposed_by')->constrained('users')->restrictOnDelete();
            $table->string('status', 12)->default('pending');
            $table->foreignUuid('decided_by')->nullable()->constrained('users')->restrictOnDelete();
            $table->timestamp('decided_at')->nullable();
            $table->string('decision_note', 500)->nullable();
            $table->timestamps();
            $table->index(['status', 'created_at']);
        });
        DB::statement("ALTER TABLE template_change_proposals ADD CONSTRAINT template_change_proposals_lang_check CHECK (lang IN ('ar','en'))");
        DB::statement("ALTER TABLE template_change_proposals ADD CONSTRAINT template_change_proposals_status_check CHECK (status IN ('pending','accepted','rejected'))");
    }

    public function down(): void
    {
        Schema::table('clinics', function (Blueprint $table): void {
            $table->dropForeign(['active_logo_id']);
        });
        Schema::table('consent_records', function (Blueprint $table): void {
            $table->dropForeign(['pdf_file_id', 'id']);
        });
        foreach ([
            'template_change_proposals', 'digital_signature_records', 'consent_events', 'consent_snapshots', 'consent_signatories',
            'consent_content_changes', 'consent_customizations', 'consent_procedures', 'ocr_jobs', 'clinic_logos', 'consent_files',
            'consent_records', 'treatment_episodes',
        ] as $t) {
            Schema::dropIfExists($t);
        }
    }
};
