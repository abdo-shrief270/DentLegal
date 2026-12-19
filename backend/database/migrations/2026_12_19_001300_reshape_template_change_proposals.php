<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * Dental Consent customisation (docs/dental-consent-api.md §10): one proposal per "submit for review", holding one
 * item per changed section and language. The first shape (one section and one language per row) could not carry a
 * submission of several blocks under one `proposal_id`. No data exists yet, so the columns simply move.
 *
 * - `version_id`: the template version the consent was composed from; the admin sees the text of that version.
 * - `result_version_id`: the draft version an accepted proposal created (never published by it).
 * - Items keep the block key for the admin's reference, the section the text belongs to, both texts, and the
 *   language. The proposed text is section text in template form: placeholders, never patient data.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('template_change_proposals', function (Blueprint $table): void {
            $table->dropForeign(['section_id']);
        });
        DB::statement('ALTER TABLE template_change_proposals DROP CONSTRAINT IF EXISTS template_change_proposals_lang_check');
        Schema::table('template_change_proposals', function (Blueprint $table): void {
            $table->dropColumn(['section_id', 'lang', 'proposed_text']);
            $table->foreignUuid('version_id')->nullable()->constrained('template_versions')->restrictOnDelete();
            $table->foreignUuid('result_version_id')->nullable()->constrained('template_versions')->restrictOnDelete();
            $table->index(['template_id', 'status']);
        });

        Schema::create('template_change_proposal_items', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('proposal_id')->constrained('template_change_proposals')->cascadeOnDelete();
            $table->unsignedSmallInteger('ordinal');
            $table->string('block_key', 40);
            // A draft's sections are replaced when the admin edits it; the ordinal and type say where the text goes.
            $table->foreignUuid('section_id')->nullable()->constrained('template_sections')->nullOnDelete();
            $table->unsignedSmallInteger('section_ordinal');
            $table->string('section_type', 32);
            $table->string('lang', 2);
            $table->text('original_text');
            $table->text('proposed_text');
            $table->unique(['proposal_id', 'ordinal']);
        });
        DB::statement("ALTER TABLE template_change_proposal_items ADD CONSTRAINT template_change_proposal_items_lang_check CHECK (lang IN ('ar','en'))");
    }

    public function down(): void
    {
        Schema::dropIfExists('template_change_proposal_items');
        Schema::table('template_change_proposals', function (Blueprint $table): void {
            $table->dropIndex(['template_id', 'status']);
            $table->dropConstrainedForeignId('result_version_id');
            $table->dropConstrainedForeignId('version_id');
            $table->foreignUuid('section_id')->nullable()->constrained('template_sections')->nullOnDelete();
            $table->string('lang', 2)->default('ar');
            $table->text('proposed_text')->default('');
        });
        DB::statement("ALTER TABLE template_change_proposals ADD CONSTRAINT template_change_proposals_lang_check CHECK (lang IN ('ar','en'))");
    }
};
