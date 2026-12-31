<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

return new class extends Migration
{
    public function up(): void
    {
        // Admin-editable settings that are not AI model choices (e.g. the daily AI spend limit).
        Schema::create('app_settings', function (Blueprint $table): void {
            $table->string('key', 64)->primary();
            $table->jsonb('value');
            $table->foreignUuid('updated_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamps();
        });

        // Eval items an admin writes from a poorly rated answer: a SYNTHETIC rewrite of the question (never the
        // dentist's own words or case facts) with the expected sources, exported into tests/eval/datasets.
        Schema::create('eval_candidates', function (Blueprint $table): void {
            $table->uuid('id')->primary();
            $table->foreignUuid('rating_id')->nullable()->constrained('ratings')->nullOnDelete();
            $table->string('topic', 60)->default('');
            $table->text('question');
            $table->boolean('answerable')->default(true);
            $table->jsonb('gold')->default('[]'); // [{source, article?, paragraph?}]
            $table->text('notes')->nullable();
            $table->foreignUuid('created_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamps();
        });
        DB::statement('CREATE INDEX eval_candidates_created ON eval_candidates (created_at)');
    }

    public function down(): void
    {
        Schema::dropIfExists('eval_candidates');
        Schema::dropIfExists('app_settings');
    }
};
