<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/** Dental Consent: the template library (DENTAL_CONSENT_PLAN.md §4.2, §6). */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('dental_specialties', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('code', 40)->unique();
            $table->string('name_ar', 120);
            $table->string('name_en', 120);
            $table->unsignedSmallInteger('ordinal')->default(0);
            $table->boolean('active')->default(true);
            $table->timestamps();
        });

        Schema::create('procedures', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('specialty_id')->constrained('dental_specialties')->restrictOnDelete();
            $table->string('code', 60)->unique();
            $table->string('name_ar', 160);
            $table->string('name_en', 160);
            // Pre-tick the two questions in the wizard; the doctor decides.
            $table->boolean('local_anaesthesia_default')->default(false);
            $table->boolean('radiography_default')->default(false);
            $table->boolean('active')->default(true);
            $table->timestamps();
            $table->index(['specialty_id', 'active']);
        });

        Schema::create('consent_templates', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->string('code', 80)->unique();
            $table->string('kind', 12);
            $table->foreignUuid('specialty_id')->nullable()->constrained('dental_specialties')->restrictOnDelete();
            $table->foreignUuid('procedure_id')->nullable()->constrained('procedures')->restrictOnDelete();
            $table->string('title_ar', 200);
            $table->string('title_en', 200);
            $table->boolean('selectable')->default(true);
            $table->string('status', 8)->default('active');
            $table->uuid('current_version_id')->nullable();
            $table->timestamps();
            $table->index(['kind', 'status']);
            $table->index('procedure_id');
        });
        DB::statement("ALTER TABLE consent_templates ADD CONSTRAINT consent_templates_kind_check CHECK (kind IN ('procedure','general','ga','module'))");
        DB::statement("ALTER TABLE consent_templates ADD CONSTRAINT consent_templates_status_check CHECK (status IN ('active','retired'))");
        // Local anaesthesia and radiography exist only as modules, so a standalone one can't be selected (§6.2).
        DB::statement("ALTER TABLE consent_templates ADD CONSTRAINT consent_templates_module_check CHECK (kind <> 'module' OR selectable = false)");

        Schema::create('template_versions', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('template_id')->constrained('consent_templates')->restrictOnDelete();
            $table->unsignedSmallInteger('version_no');
            $table->string('status', 12)->default('draft');
            $table->string('layout', 16)->default('side_by_side');
            $table->string('clinical_reviewer', 160)->nullable();
            $table->string('legal_reviewer', 160)->nullable();
            $table->date('approved_on')->nullable();
            $table->foreignUuid('published_by')->nullable()->constrained('users')->restrictOnDelete();
            $table->timestamp('published_at')->nullable();
            $table->char('content_hash', 64)->nullable();
            $table->timestamps();
            $table->unique(['template_id', 'version_no']);
        });
        DB::statement("ALTER TABLE template_versions ADD CONSTRAINT template_versions_status_check CHECK (status IN ('draft','published','archived'))");
        DB::statement("ALTER TABLE template_versions ADD CONSTRAINT template_versions_layout_check CHECK (layout IN ('side_by_side','sequential'))");
        // Publishing needs both reviewers' names and the approval date (§6.6).
        DB::statement("ALTER TABLE template_versions ADD CONSTRAINT template_versions_published_check CHECK (status <> 'published' OR (
            btrim(coalesce(clinical_reviewer, '')) <> '' AND btrim(coalesce(legal_reviewer, '')) <> ''
            AND approved_on IS NOT NULL AND published_at IS NOT NULL))");
        Schema::table('consent_templates', function (Blueprint $table): void {
            $table->foreign('current_version_id')->references('id')->on('template_versions')->restrictOnDelete();
        });

        Schema::create('template_sections', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('version_id')->constrained('template_versions')->cascadeOnDelete();
            $table->unsignedSmallInteger('ordinal');
            $table->string('section_type', 24);
            $table->string('dedupe_key', 80)->nullable(); // general statements with the same key appear once (§6.3)
            $table->string('condition', 20)->default('always');
            $table->text('body_ar');
            $table->text('body_en');
            $table->string('edit_policy', 20)->default('locked');
            $table->boolean('mandatory')->default(false);
            $table->boolean('review_on_change')->default(false);
            $table->timestamps();
            $table->unique(['version_id', 'ordinal']);
        });
        DB::statement("ALTER TABLE template_sections ADD CONSTRAINT template_sections_type_check CHECK (section_type IN (
            'description','objectives','benefits','risks','alternatives','refusal_consequences','post_care','local_anaesthesia',
            'radiography','patient_questions','patient_ack','doctor_ack','guardian','general'))");
        DB::statement("ALTER TABLE template_sections ADD CONSTRAINT template_sections_condition_check CHECK (\"condition\" IN ('always','local_anaesthesia','radiography','minor'))");
        DB::statement("ALTER TABLE template_sections ADD CONSTRAINT template_sections_policy_check CHECK (edit_policy IN ('locked','editable','addition_only','deletion_restricted'))");

        // A published version never changes; it can only be archived. Its sections are frozen with it.
        DB::unprepared(<<<'SQL'
            CREATE OR REPLACE FUNCTION template_versions_guard() RETURNS trigger AS $$
            BEGIN
                IF OLD.status = 'draft' THEN
                    RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
                END IF;
                IF TG_OP = 'UPDATE' AND OLD.status = 'published' AND NEW.status = 'archived'
                    AND to_jsonb(NEW) - ARRAY['status','updated_at'] = to_jsonb(OLD) - ARRAY['status','updated_at'] THEN
                    RETURN NEW;
                END IF;
                RAISE EXCEPTION 'template_versions: a published version is immutable' USING ERRCODE = 'insufficient_privilege';
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER template_versions_immutable BEFORE UPDATE OR DELETE ON template_versions
                FOR EACH ROW EXECUTE FUNCTION template_versions_guard();

            CREATE OR REPLACE FUNCTION template_sections_guard() RETURNS trigger AS $$
            DECLARE
                version_status text;
            BEGIN
                IF TG_OP <> 'INSERT' THEN
                    -- No row: the draft version itself is being deleted and takes its sections along.
                    SELECT status INTO version_status FROM template_versions WHERE id = OLD.version_id;
                    IF version_status <> 'draft' THEN
                        RAISE EXCEPTION 'template_sections: a published version is immutable' USING ERRCODE = 'insufficient_privilege';
                    END IF;
                END IF;
                IF TG_OP <> 'DELETE' THEN
                    SELECT status INTO version_status FROM template_versions WHERE id = NEW.version_id;
                    IF version_status IS DISTINCT FROM 'draft' THEN
                        RAISE EXCEPTION 'template_sections: a published version is immutable' USING ERRCODE = 'insufficient_privilege';
                    END IF;
                END IF;
                RETURN CASE WHEN TG_OP = 'DELETE' THEN OLD ELSE NEW END;
            END;
            $$ LANGUAGE plpgsql;
            CREATE TRIGGER template_sections_immutable BEFORE INSERT OR UPDATE OR DELETE ON template_sections
                FOR EACH ROW EXECUTE FUNCTION template_sections_guard();
        SQL);
    }

    public function down(): void
    {
        Schema::table('consent_templates', function (Blueprint $table): void {
            $table->dropForeign(['current_version_id']);
        });
        foreach (['template_sections', 'template_versions', 'consent_templates', 'procedures', 'dental_specialties'] as $t) {
            Schema::dropIfExists($t);
        }
        DB::unprepared('DROP FUNCTION IF EXISTS template_sections_guard(); DROP FUNCTION IF EXISTS template_versions_guard();');
    }
};
