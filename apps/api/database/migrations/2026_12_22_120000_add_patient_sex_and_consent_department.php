<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Two optional header fields of the client's paper forms (docs/dental-consent-api.md §4, §8):
 *
 * - `patients.sex`: «الجنس / Sex», `male` or `female`, encrypted by the application like the age. Typed by staff,
 *   never read from the examination sheet, never required.
 * - `consent_records.department`: «القسم / الوحدة / Dept.», free text of up to 60 characters per record, frozen into
 *   the document header like the other header fields.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('patients', function (Blueprint $table): void {
            $table->text('sex')->nullable(); // encrypted (application level)
        });
        Schema::table('consent_records', function (Blueprint $table): void {
            $table->string('department', 60)->nullable();
        });
    }

    public function down(): void
    {
        Schema::table('consent_records', function (Blueprint $table): void {
            $table->dropColumn('department');
        });
        Schema::table('patients', function (Blueprint $table): void {
            $table->dropColumn('sex');
        });
    }
};
