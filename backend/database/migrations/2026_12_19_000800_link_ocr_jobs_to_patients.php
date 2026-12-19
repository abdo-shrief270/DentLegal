<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * The patient a confirmed OCR job was confirmed for (docs/dental-consent-api.md §7, §8), so creating a consent with
 * `identity_source = ocr` can check that the job belongs to that patient. An id, never a value read from the sheet.
 * The composite key keeps the job and the patient on the same doctor and clinic.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('ocr_jobs', function (Blueprint $table): void {
            $table->uuid('patient_id')->nullable();
            $table->foreign(['patient_id', 'doctor_id', 'clinic_id'])->references(['id', 'doctor_id', 'clinic_id'])->on('patients')->restrictOnDelete();
            $table->index('patient_id');
        });
    }

    public function down(): void
    {
        Schema::table('ocr_jobs', function (Blueprint $table): void {
            $table->dropForeign(['patient_id', 'doctor_id', 'clinic_id']);
            $table->dropIndex(['patient_id']);
            $table->dropColumn('patient_id');
        });
    }
};
