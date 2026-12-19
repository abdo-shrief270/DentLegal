<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;

/**
 * OCR jobs (docs/dental-consent-api.md §7): the image size the app draws the boxes on, why a reading failed, and the
 * two end states, `expired` (the cached values are gone, or nobody confirmed within a day) and `confirmed`. Still no
 * column for the values read from the sheet.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('ocr_jobs', function (Blueprint $table): void {
            $table->unsignedSmallInteger('image_width')->nullable();
            $table->unsignedSmallInteger('image_height')->nullable();
            $table->string('error_code', 24)->nullable();
            $table->index(['status', 'created_at']);
        });
        DB::statement('ALTER TABLE ocr_jobs DROP CONSTRAINT ocr_jobs_status_check');
        DB::statement("ALTER TABLE ocr_jobs ADD CONSTRAINT ocr_jobs_status_check CHECK (status IN ('pending','processing','completed','failed','expired','confirmed'))");
        DB::statement("ALTER TABLE ocr_jobs ADD CONSTRAINT ocr_jobs_error_code_check CHECK (error_code IS NULL OR error_code IN ('unreadable_image','docgen_unavailable'))");
    }

    public function down(): void
    {
        DB::statement('ALTER TABLE ocr_jobs DROP CONSTRAINT ocr_jobs_error_code_check');
        DB::statement('ALTER TABLE ocr_jobs DROP CONSTRAINT ocr_jobs_status_check');
        DB::statement("UPDATE ocr_jobs SET status = 'completed' WHERE status IN ('expired','confirmed')");
        DB::statement("ALTER TABLE ocr_jobs ADD CONSTRAINT ocr_jobs_status_check CHECK (status IN ('pending','processing','completed','failed'))");
        Schema::table('ocr_jobs', function (Blueprint $table): void {
            $table->dropIndex(['status', 'created_at']);
            $table->dropColumn(['image_width', 'image_height', 'error_code']);
        });
    }
};
