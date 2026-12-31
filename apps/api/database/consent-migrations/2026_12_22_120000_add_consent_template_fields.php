<?php

declare(strict_types=1);

use Illuminate\Database\Migrations\Migration;
use Illuminate\Database\Schema\Blueprint;
use Illuminate\Support\Facades\Schema;

/**
 * Template-defined form fields (docs/dental-consent-template-format.md, `@field`): the boxes of the client's paper forms
 * («التاريخ الطبي», «نوع التقويم», …).
 *
 * - `template_versions.fields`: the ordered field definitions of a version, frozen with it when it is published (the
 *   version's existing guard already covers every column).
 * - `consent_procedures.fields`: what the doctor ticked or typed for that procedure, `{key: answer}`, checked against
 *   the version's fields when the consent is created.
 */
return new class extends Migration
{
    public function up(): void
    {
        Schema::table('template_versions', function (Blueprint $table): void {
            $table->jsonb('fields')->default('[]');
        });
        Schema::table('consent_procedures', function (Blueprint $table): void {
            $table->jsonb('fields')->default('{}');
        });
    }

    public function down(): void
    {
        Schema::table('consent_procedures', function (Blueprint $table): void {
            $table->dropColumn('fields');
        });
        Schema::table('template_versions', function (Blueprint $table): void {
            $table->dropColumn('fields');
        });
    }
};
