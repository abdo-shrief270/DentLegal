<?php

declare(strict_types=1);

namespace App\Modules\Consent\Console;

use App\Modules\Consent\Library\Import\TemplateImporter;
use Illuminate\Console\Command;

/**
 * Loads template files (docs/dental-consent-template-format.md) into the library as draft versions. A directory
 * loads every `*.txt` file in it, in name order; each file is its own transaction, so one bad file stops nothing else.
 */
final class ImportTemplates extends Command
{
    protected $signature = 'dc:templates:import {path : A template file, or a directory of *.txt template files} {--dry-run : Validate only}';

    protected $description = 'Import Dental Consent template files as draft versions';

    public function handle(TemplateImporter $importer): int
    {
        $path = (string) $this->argument('path');
        $files = is_dir($path) ? (glob(rtrim($path, '/').'/*.txt') ?: []) : [$path];
        sort($files);
        if ($files === [] || ! is_file($files[0])) {
            $this->error("No template file at {$path}.");

            return self::FAILURE;
        }

        $dryRun = (bool) $this->option('dry-run');
        $failed = 0;
        foreach ($files as $file) {
            $text = (string) file_get_contents($file);
            $report = $importer->import($text, $dryRun);
            $name = basename($file);
            foreach ($report->warnings as $w) {
                $this->warn("{$name}:{$w['line']}: warning: {$w['message']}");
            }
            if (! $report->ok()) {
                $failed++;
                foreach ($report->errors as $e) {
                    $this->error("{$name}:{$e['line']}: {$e['message']}");
                }

                continue;
            }
            $code = $report->template->code ?? '?';
            $this->info($dryRun ? "{$name}: {$code} is valid." : "{$name}: {$code} ".($report->created ? 'created' : 'updated').' as a draft.');
        }

        $this->line(sprintf('%d file(s), %d with errors%s.', count($files), $failed, $dryRun ? ' (dry run, nothing saved)' : ''));

        return $failed === 0 ? self::SUCCESS : self::FAILURE;
    }
}
