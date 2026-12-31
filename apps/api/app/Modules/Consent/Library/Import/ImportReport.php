<?php

declare(strict_types=1);

namespace App\Modules\Consent\Library\Import;

/** What the validator and the loader found. Errors block the import; warnings never do. */
final class ImportReport
{
    /** @var list<array{line: int, message: string}> */
    public array $errors = [];

    /** @var list<array{line: int, message: string}> */
    public array $warnings = [];

    public ?ParsedTemplate $template = null;

    public ?string $templateId = null;

    public ?string $versionId = null;

    public bool $created = false;

    public function error(int $line, string $message): void
    {
        $this->errors[] = ['line' => $line, 'message' => $message];
    }

    public function warning(int $line, string $message): void
    {
        $this->warnings[] = ['line' => $line, 'message' => $message];
    }

    public function ok(): bool
    {
        return $this->errors === [];
    }

    /** Errors and warnings in file order. */
    public function sort(): void
    {
        $byLine = fn (array $a, array $b): int => $a['line'] <=> $b['line'];
        usort($this->errors, $byLine);
        usort($this->warnings, $byLine);
    }
}
