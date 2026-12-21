<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * The stages follow the complaint's path as the client set it out (statements, settlement, court and objections,
 * insurance), with five outcomes. The first stage now stores the stage the dentist picked, and each stage keeps the
 * details only it asks for in `stage_data` (encrypted). Drafts take one format per stage.
 */
return new class extends Migration
{
    private const STAGES = "'report_statement','investigation_statement','settlement','court_memo','conviction_appeal','conviction_supreme_court','violation_objection','discipline_appeal','discipline_supreme_court','insurance_claim'";

    public function up(): void
    {
        DB::statement('ALTER TABLE cases DROP CONSTRAINT cases_stage_check');
        DB::statement('ALTER TABLE cases DROP CONSTRAINT cases_outcome_check');
        DB::statement('ALTER TABLE drafts DROP CONSTRAINT drafts_response_type_check');
        Schema::table('cases', function (Blueprint $table) {
            $table->string('stage', 32)->nullable()->change();
            $table->text('stage_data')->nullable()->after('stage');
        });
        Schema::table('drafts', function (Blueprint $table) {
            $table->string('response_type', 32)->default('general')->change();
        });

        DB::statement("UPDATE cases SET stage = CASE stage
            WHEN 'statement' THEN 'report_statement' WHEN 'investigation' THEN 'investigation_statement'
            WHEN 'defense_memo' THEN 'court_memo' WHEN 'appeal' THEN 'conviction_appeal'
            WHEN 'disciplinary' THEN 'violation_objection' WHEN 'grievance' THEN 'discipline_appeal' ELSE stage END
            WHERE stage IS NOT NULL");
        DB::statement("UPDATE cases SET outcome = CASE outcome
            WHEN 'no_liability' THEN 'acquitted' WHEN 'liability_found' THEN 'convicted' WHEN 'professional_violation' THEN 'convicted'
            WHEN 'dismissed' THEN 'dismissed' WHEN 'settled' THEN 'settled' ELSE NULL END
            WHERE outcome IS NOT NULL");
        DB::statement('UPDATE cases SET outcome_note = NULL, outcome_at = NULL WHERE outcome IS NULL');

        DB::statement('ALTER TABLE cases ADD CONSTRAINT cases_stage_check CHECK (stage IN ('.self::STAGES.'))');
        DB::statement("ALTER TABLE cases ADD CONSTRAINT cases_outcome_check CHECK (outcome IN ('dismissed','settled','acquitted','convicted','compensated'))");
        DB::statement("ALTER TABLE drafts ADD CONSTRAINT drafts_response_type_check CHECK (response_type IN ('general','statement',".str_replace("'settlement',", '', self::STAGES).'))');
    }

    public function down(): void
    {
        DB::statement('ALTER TABLE drafts DROP CONSTRAINT drafts_response_type_check');
        DB::statement('ALTER TABLE cases DROP CONSTRAINT cases_outcome_check');
        DB::statement('ALTER TABLE cases DROP CONSTRAINT cases_stage_check');
        DB::statement("UPDATE drafts SET response_type = 'statement' WHERE response_type <> 'general'");
        DB::statement("UPDATE cases SET stage = CASE stage
            WHEN 'report_statement' THEN 'statement' WHEN 'investigation_statement' THEN 'investigation'
            WHEN 'court_memo' THEN 'defense_memo' WHEN 'conviction_appeal' THEN 'appeal' WHEN 'conviction_supreme_court' THEN 'appeal'
            WHEN 'violation_objection' THEN 'disciplinary' WHEN 'discipline_appeal' THEN 'grievance' WHEN 'discipline_supreme_court' THEN 'grievance'
            ELSE stage END");
        DB::statement('UPDATE cases SET stage = NULL WHERE root_case_id IS NULL');
        DB::statement("UPDATE cases SET outcome = CASE outcome
            WHEN 'acquitted' THEN 'no_liability' WHEN 'convicted' THEN 'liability_found' WHEN 'compensated' THEN 'insurance_claim' ELSE outcome END");
        Schema::table('cases', function (Blueprint $table) {
            $table->dropColumn('stage_data');
        });
        DB::statement("ALTER TABLE cases ADD CONSTRAINT cases_stage_check CHECK (stage IN ('statement','investigation','settlement','defense_memo','appeal','disciplinary','grievance','insurance_claim'))");
        DB::statement("ALTER TABLE cases ADD CONSTRAINT cases_outcome_check CHECK (outcome IN ('dismissed','settled','liability_found','no_liability','appealed','professional_violation','grievance','insurance_claim','insurance_dispute'))");
        DB::statement("ALTER TABLE drafts ADD CONSTRAINT drafts_response_type_check CHECK (response_type IN ('general','statement'))");
    }
};
