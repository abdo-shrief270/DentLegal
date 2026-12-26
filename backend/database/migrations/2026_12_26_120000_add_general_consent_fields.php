<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Form fields on a general consent (docs/dental-consent-template-format.md, `@field`; docs/dental-consent-api.md §8):
 *
 * - `consent_records.fields`: what the doctor ticked or typed for the general template's fields, `{key: answer}`,
 *   checked against that version's fields when the consent is created; `{}` on every other record.
 * - `consent_records.general_template_version_id`: the general template version the record was composed from, so the
 *   document header can print the fields with their labels and options as that version defines them. Null on
 *   treatment, GA, withdrawal and addendum records, and on general records made before this column.
 *
 * A signed record stays frozen as a whole by `consent_records_no_change_after_signing`.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('consent_records', function (Blueprint $table): void {
            $table->jsonb('fields')->default('{}');
            $table->foreignUuid('general_template_version_id')->nullable()->constrained('template_versions')->restrictOnDelete();
        });
    }

    public function down(): void
    {
        Schema::table('consent_records', function (Blueprint $table): void {
            $table->dropConstrainedForeignId('general_template_version_id');
            $table->dropColumn('fields');
        });
    }
};
