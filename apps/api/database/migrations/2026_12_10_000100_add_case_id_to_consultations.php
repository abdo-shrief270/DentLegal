<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Follow-up questions on an analysed case: one consultation thread per case, answered with the case's facts and
 * analysis. Deleted with the case (its retention rules apply to the thread too).
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('consultations', function (Blueprint $table): void {
            $table->foreignUuid('case_id')->nullable()->after('user_id')->constrained('cases')->cascadeOnDelete();
            $table->unique('case_id');
        });
    }

    public function down(): void
    {
        Schema::table('consultations', function (Blueprint $table): void {
            $table->dropConstrainedForeignId('case_id');
        });
    }
};
