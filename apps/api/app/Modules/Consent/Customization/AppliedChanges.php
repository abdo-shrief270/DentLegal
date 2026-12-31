<?php

declare(strict_types=1);

namespace App\Modules\Consent\Customization;

use App\Modules\Consent\Enums\ContentChangeType;

/** What ChangeApplier produced: the new blocks and the rows to record, or the per-change errors. */
final class AppliedChanges
{
    /**
     * @param  list<array<string, mixed>>  $blocks
     * @param  list<array{section_ref: string, lang: string, change_type: ContentChangeType, original_text: ?string, new_text: ?string, reason: ?string, review_flag: bool}>  $rows
     * @param  list<array{index: int, code: string, message: string}>  $errors
     * @param  list<string>  $reviewKeys  blocks with `review_on_change` that a change touched
     */
    public function __construct(
        public readonly array $blocks,
        public readonly array $rows,
        public readonly array $errors,
        public readonly array $reviewKeys,
    ) {}

    public function failed(): bool
    {
        return $this->errors !== [];
    }
}
