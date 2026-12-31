<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * The procedural stage a draft answers (the client's response types): `statement` is the dentist's إفادة, `general`
 * the original free-form reply (facts, defenses, requests), which every existing draft is.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('drafts', function (Blueprint $table) {
            $table->string('response_type', 24)->default('general')->after('analysis_id');
        });
        DB::statement("ALTER TABLE drafts ADD CONSTRAINT drafts_response_type_check CHECK (response_type IN ('general','statement'))");
    }

    public function down(): void
    {
        Schema::table('drafts', function (Blueprint $table) {
            $table->dropColumn('response_type');
        });
    }
};
