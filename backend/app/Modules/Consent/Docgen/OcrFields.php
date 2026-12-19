<?php

declare(strict_types=1);

namespace App\Modules\Consent\Docgen;

/**
 * What docgen read from an examination sheet: exactly the three identity fields, nothing else from the sheet
 * (DENTAL_CONSENT_PLAN.md §7). These values are patient data: they go to the encrypted cache, never to the database
 * or a log.
 */
final class OcrFields
{
    public const NAMES = ['full_name', 'national_id', 'medical_file_no'];

    /** @param array{full_name: OcrField, national_id: OcrField, medical_file_no: OcrField} $fields */
    public function __construct(
        public readonly int $width,
        public readonly int $height,
        public readonly array $fields,
    ) {}

    /** @param array<mixed> $raw */
    public static function fromArray(array $raw): self
    {
        $fields = is_array($raw['fields'] ?? null) ? $raw['fields'] : [];

        return new self(
            is_int($raw['width'] ?? null) ? $raw['width'] : 0,
            is_int($raw['height'] ?? null) ? $raw['height'] : 0,
            [
                'full_name' => OcrField::fromArray($fields['full_name'] ?? null),
                'national_id' => OcrField::fromArray($fields['national_id'] ?? null),
                'medical_file_no' => OcrField::fromArray($fields['medical_file_no'] ?? null),
            ],
        );
    }

    /**
     * The three confidences, the only part of a reading that may be stored on the job.
     *
     * @return array<string, float>
     */
    public function confidences(): array
    {
        return array_map(fn (OcrField $f): float => $f->confidence, $this->fields);
    }

    /** @return array{width: int, height: int, fields: array<string, array<string, mixed>>} */
    public function toArray(): array
    {
        return ['width' => $this->width, 'height' => $this->height, 'fields' => array_map(fn (OcrField $f): array => $f->toArray(), $this->fields)];
    }
}
