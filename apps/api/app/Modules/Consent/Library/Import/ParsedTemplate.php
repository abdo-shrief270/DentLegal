<?php

declare(strict_types=1);

namespace App\Modules\Consent\Library\Import;

use App\Modules\Consent\Enums\LanguageLayout;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Library\SectionData;

/** A template file that passed the syntax and content checks. Codes still have to be resolved against the database. */
final class ParsedTemplate
{
    /**
     * @param  list<SectionData>  $sections
     * @param  array<string, int>  $lines  The file line of each header key, for later errors.
     * @param  list<array{key: string, type: string, label_ar: string, label_en: string, required: bool, other: bool, options: list<array{key: string, label_ar: string, label_en: string}>}>  $fields  The `@field` blocks, in file order.
     */
    public function __construct(
        public readonly string $code,
        public readonly TemplateKind $kind,
        public readonly ?string $specialtyCode,
        public readonly ?string $procedureCode,
        public readonly string $titleAr,
        public readonly string $titleEn,
        public readonly LanguageLayout $layout,
        public readonly bool $selectable,
        public readonly array $sections,
        public readonly array $lines,
        public readonly array $fields = [],
    ) {}

    public function line(string $key): int
    {
        return $this->lines[$key] ?? 1;
    }
}
