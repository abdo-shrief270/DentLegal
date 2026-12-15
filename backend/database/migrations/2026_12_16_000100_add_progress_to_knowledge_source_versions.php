<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/** Indexing progress ({stage, done, total}), written by ai-svc while it works and shown in the admin dashboard. */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('knowledge_source_versions', function (Blueprint $table): void {
            $table->jsonb('progress')->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('knowledge_source_versions', function (Blueprint $table): void {
            $table->dropColumn('progress');
        });
    }
};
