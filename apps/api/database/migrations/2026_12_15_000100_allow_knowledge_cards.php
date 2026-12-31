<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

/** Knowledge-cards sources (docs/ingestion/knowledge-cards.md): judicial reasonings, ingested card by card. */
return new class extends Migration
{
    public function up(): void
    {
        $this->constraints(
            "'law','regulation','job_description','guideline','judicial_reasoning'",
            "'text_layer','ocr','llm_transcription','cards'",
            "'article','regulation','definition','section','form','card'",
        );
    }

    public function down(): void
    {
        $this->constraints(
            "'law','regulation','job_description','guideline'",
            "'text_layer','ocr','llm_transcription'",
            "'article','regulation','definition','section','form'",
        );
    }

    private function constraints(string $types, string $methods, string $chunkTypes): void
    {
        DB::statement('ALTER TABLE knowledge_sources DROP CONSTRAINT ks_type_check');
        DB::statement("ALTER TABLE knowledge_sources ADD CONSTRAINT ks_type_check CHECK (type IN ({$types}))");
        DB::statement('ALTER TABLE knowledge_source_versions DROP CONSTRAINT ksv_method_check');
        DB::statement("ALTER TABLE knowledge_source_versions ADD CONSTRAINT ksv_method_check CHECK (extraction_method IS NULL OR extraction_method IN ({$methods}))");
        DB::statement('ALTER TABLE knowledge_chunks DROP CONSTRAINT kc_type_check');
        DB::statement("ALTER TABLE knowledge_chunks ADD CONSTRAINT kc_type_check CHECK (chunk_type IN ({$chunkTypes}))");
    }
};
