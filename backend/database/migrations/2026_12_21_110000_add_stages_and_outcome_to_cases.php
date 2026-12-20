<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Procedural stages within one case (the client's response types). A later stage is its own `cases` row with the
 * first stage as `root_case_id` and the stage before it as `parent_case_id`, so it reuses the whole pipeline,
 * review and credit flow; the app shows the chain as one case. The first stage keeps both null and its stage comes
 * from its case type. The final outcome is recorded once, on the first stage. A dentist who completes the «(…)»
 * gaps of an AI draft saves a `dentist` version.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('cases', function (Blueprint $table) {
            $table->foreignUuid('root_case_id')->nullable()->after('dentist_id')->constrained('cases')->cascadeOnDelete();
            $table->foreignUuid('parent_case_id')->nullable()->after('root_case_id')->constrained('cases')->cascadeOnDelete();
            $table->string('stage', 24)->nullable()->after('parent_case_id');
            $table->string('outcome', 32)->nullable();
            $table->string('outcome_note', 1000)->nullable();
            $table->timestamp('outcome_at')->nullable();
            $table->index('root_case_id');
        });
        DB::statement("ALTER TABLE cases ADD CONSTRAINT cases_stage_check CHECK (stage IN ('statement','investigation','settlement','defense_memo','appeal','disciplinary','grievance','insurance_claim'))");
        DB::statement("ALTER TABLE cases ADD CONSTRAINT cases_outcome_check CHECK (outcome IN ('dismissed','settled','liability_found','no_liability','appealed','professional_violation','grievance','insurance_claim','insurance_dispute'))");
        DB::statement('ALTER TABLE cases ADD CONSTRAINT cases_stage_chain_check CHECK ((root_case_id IS NULL) = (parent_case_id IS NULL) AND (root_case_id IS NULL OR stage IS NOT NULL))');
        DB::statement('ALTER TABLE draft_versions DROP CONSTRAINT draft_versions_author_check');
        DB::statement("ALTER TABLE draft_versions ADD CONSTRAINT draft_versions_author_check CHECK (author_type IN ('ai','lawyer','dentist'))");
    }

    public function down(): void
    {
        DB::statement('ALTER TABLE draft_versions DROP CONSTRAINT draft_versions_author_check');
        DB::statement("ALTER TABLE draft_versions ADD CONSTRAINT draft_versions_author_check CHECK (author_type IN ('ai','lawyer'))");
        DB::statement('ALTER TABLE cases DROP CONSTRAINT cases_stage_chain_check');
        DB::statement('ALTER TABLE cases DROP CONSTRAINT cases_outcome_check');
        DB::statement('ALTER TABLE cases DROP CONSTRAINT cases_stage_check');
        Schema::table('cases', function (Blueprint $table) {
            $table->dropIndex(['root_case_id']);
            $table->dropConstrainedForeignId('parent_case_id');
            $table->dropConstrainedForeignId('root_case_id');
            $table->dropColumn(['stage', 'outcome', 'outcome_note', 'outcome_at']);
        });
    }
};
