<?php

declare(strict_types=1);

namespace App\Modules\Consent\Composition;

use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Models\TemplateSection;

/** The composer's working lists (see Composer); `ordered()` applies rule 5. */
final class Buckets
{
    /** @var list<array<string, mixed>> */
    private array $procedure = [];

    /** @var list<array<string, mixed>> */
    private array $body = [];

    /** @var list<array<string, mixed>> */
    private array $module = [];

    /** @var list<array<string, mixed>> */
    private array $general = [];

    /** @var array<int, list<array<string, mixed>>> */
    private array $closing = [];

    /** @var array<string, true> */
    private array $seen = [];

    /** @param array<string, mixed> $block */
    public function add(TemplateSection $section, array $block, bool $body = false): void
    {
        $rank = Composer::closingRank($section->section_type->value);
        $isGeneral = $section->dedupe_key !== null || $section->section_type === SectionType::General;
        if ($rank === null && ! $isGeneral) {
            $body ? $this->body[] = $block : $this->procedure[] = $block;

            return;
        }
        // Rule 4: the same statement only when the dedupe_key is the same; the first one wins.
        if ($section->dedupe_key !== null) {
            if (isset($this->seen[$section->dedupe_key])) {
                return;
            }
            $this->seen[$section->dedupe_key] = true;
        }
        if ($rank !== null) {
            $this->closing[$rank][] = $block;
        } else {
            $this->general[] = $block;
        }
    }

    /** @param array<string, mixed> $block */
    public function addModule(array $block): void
    {
        $this->module[] = $block;
    }

    /** @return list<array<string, mixed>> */
    public function ordered(): array
    {
        ksort($this->closing);
        $closing = $this->closing === [] ? [] : array_merge(...array_values($this->closing));

        return [...$this->procedure, ...$this->body, ...$this->module, ...$this->general, ...$closing];
    }
}
