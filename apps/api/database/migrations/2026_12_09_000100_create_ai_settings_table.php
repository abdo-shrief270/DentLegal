<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * The Claude model and effort an admin picked for each use of AI (consult, case analysis, case draft, knowledge-base
 * transcription). A use without a row runs on the defaults in config/dentlegal.php (ai.uses).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::create('ai_settings', function (Blueprint $table): void {
            $table->string('use', 32)->primary();
            $table->string('model', 60);
            $table->string('effort', 10);
            $table->foreignUuid('updated_by')->nullable()->constrained('users')->nullOnDelete();
            $table->timestamps();
        });
    }

    public function down(): void
    {
        Schema::dropIfExists('ai_settings');
    }
};
