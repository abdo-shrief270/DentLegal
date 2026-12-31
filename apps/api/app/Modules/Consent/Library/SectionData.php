<?php

declare(strict_types=1);

namespace App\Modules\Consent\Library;

use App\Modules\Consent\Enums\EditPolicy;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Models\TemplateSection;

/** One section of a template version before it is stored; its position in the list is its ordinal. */
final class SectionData
{
    public function __construct(
        public readonly SectionType $type,
        public readonly SectionCondition $condition,
        public readonly ?string $dedupeKey,
        public readonly EditPolicy $editPolicy,
        public readonly bool $mandatory,
        public readonly bool $reviewOnChange,
        public readonly string $bodyAr,
        public readonly string $bodyEn,
    ) {}

    public static function fromModel(TemplateSection $section): self
    {
        return new self(
            $section->section_type, $section->condition, $section->dedupe_key, $section->edit_policy,
            $section->mandatory, $section->review_on_change, $section->body_ar, $section->body_en,
        );
    }

    /**
     * The canonical form behind the content hash: fixed key order, enum values, no ids or timestamps.
     *
     * @return array<string, bool|int|string|null>
     */
    public function canonical(int $ordinal): array
    {
        return [
            'ordinal' => $ordinal,
            'section_type' => $this->type->value,
            'condition' => $this->condition->value,
            'dedupe_key' => $this->dedupeKey,
            'edit_policy' => $this->editPolicy->value,
            'mandatory' => $this->mandatory,
            'review_on_change' => $this->reviewOnChange,
            'body_ar' => $this->bodyAr,
            'body_en' => $this->bodyEn,
        ];
    }
}
