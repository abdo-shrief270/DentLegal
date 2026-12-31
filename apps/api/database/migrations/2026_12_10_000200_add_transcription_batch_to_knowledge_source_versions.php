<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** The Message Batches transcription an ingestion is waiting for (half price; usually within the hour, at most 24 h). */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('knowledge_source_versions', function (Blueprint $table): void {
            $table->string('transcription_batch_id', 100)->nullable();
            $table->timestamp('transcription_batch_at')->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('knowledge_source_versions', function (Blueprint $table): void {
            $table->dropColumn(['transcription_batch_id', 'transcription_batch_at']);
        });
    }
};
