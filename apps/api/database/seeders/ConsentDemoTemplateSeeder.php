<?php

namespace Database\Seeders;

use App\Modules\Consent\Library\Import\TemplateImporter;
use Illuminate\Database\Seeder;
use RuntimeException;

/**
 * A few synthetic **draft** templates for demos and tests (dev and staging, never production), loaded through the
 * importer from database/seeders/consent-templates/*.txt. Their text is placeholder wording, clearly marked as an
 * unapproved draft; the real library is a separate content task (DENTAL_CONSENT_PLAN.md §6.6).
 */
class ConsentDemoTemplateSeeder extends Seeder
{
    public const DIR = __DIR__.'/consent-templates';

    public function run(TemplateImporter $importer): void
    {
        if (app()->isProduction()) {
            throw new RuntimeException('ConsentDemoTemplateSeeder must not run in production.');
        }

        $this->call(ConsentLibrarySeeder::class);
        ConsentLibrarySeeder::importOnce($importer, self::DIR);
    }
}
