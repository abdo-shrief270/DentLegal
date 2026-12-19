<?php

declare(strict_types=1);

namespace App\Modules\Consent\Docgen;

use App\Modules\Consent\Patients\PatientInput;
use App\Modules\Consent\Patients\PatientRules;

/**
 * What docgen read from an examination sheet: exactly the five identity fields, nothing else from the sheet
 * (docs/dental-consent-api.md §9.3; never the doctor's name, a birth date or an address). These values are patient
 * data: they go to the encrypted cache, never to the database or a log.
 *
 * - `mobile` is `05XXXXXXXX` when it reads as a Saudi mobile number; anything else is kept as read and uncertain.
 * - `age` is whole years (0–120) written next to an age label; anything else is unread. It is never computed.
 * - A field an older docgen doesn't send is unread.
 */
final class OcrFields
{
    public const NAMES = ['full_name', 'national_id', 'mobile', 'age', 'medical_file_no'];

    /** @param array<string, OcrField> $fields the five NAMES, in that order */
    public function __construct(
        public readonly int $width,
        public readonly int $height,
        public readonly array $fields,
    ) {}

    /** @param array<mixed> $raw */
    public static function fromArray(array $raw): self
    {
        $rawFields = is_array($raw['fields'] ?? null) ? $raw['fields'] : [];
        $fields = [];
        foreach (self::NAMES as $name) {
            $fields[$name] = OcrField::fromArray($rawFields[$name] ?? null);
        }
        $fields['mobile'] = self::mobile($fields['mobile']);
        $fields['age'] = self::age($fields['age']);

        return new self(
            is_int($raw['width'] ?? null) ? $raw['width'] : 0,
            is_int($raw['height'] ?? null) ? $raw['height'] : 0,
            $fields,
        );
    }

    /**
     * The five confidences, the only part of a reading that may be stored on the job.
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

    private static function mobile(OcrField $field): OcrField
    {
        if ($field->value === null) {
            return $field;
        }
        $e164 = PatientInput::mobile((string) $field->value);

        return $e164 === null ? $field->withValue((string) $field->value, true) : $field->withValue('0'.substr($e164, 4), false);
    }

    private static function age(OcrField $field): OcrField
    {
        $age = $field->value === null ? null : PatientInput::age($field->value);
        if ($age === null || $age > PatientRules::AGE_MAX) {
            return OcrField::unread();
        }

        return $field->withValue($age, false);
    }
}
