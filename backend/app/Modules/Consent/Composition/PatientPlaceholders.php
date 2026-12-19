<?php

declare(strict_types=1);

namespace App\Modules\Consent\Composition;

use App\Modules\Consent\Enums\IdentifierType;
use App\Modules\Consent\Models\Patient;
use App\Modules\Consent\Models\PatientIdentifier;
use App\Modules\Consent\Patients\PatientMasks;
use App\Support\Api\ApiException;

/**
 * The placeholders filled from the patient (docs/dental-consent-api.md §9.5): `{{patient_name}}`,
 * `{{patient_national_id}}` (in full, as in the document header), `{{patient_mobile}}` (always masked), `{{patient_age}}` and
 * `{{medical_record_number}}` (the most recent file number, as typed).
 *
 * The stored revisions keep these placeholders as written; they are filled when the document is shown, so no patient
 * value is copied into the content. The name, national ID and mobile are required: a consent whose content uses one
 * the patient lacks is refused at creation (422 `placeholder_missing`). An optional one that is missing (age, file
 * number) removes the whole line that holds it, so the document never shows `null`, an empty value or a leftover
 * `{{…}}`.
 */
final class PatientPlaceholders
{
    public const REQUIRED = ['patient_name', 'patient_national_id', 'patient_mobile'];

    public const OPTIONAL = ['patient_age', 'medical_record_number'];

    private const PATTERN = '/\{\{\s*([^{}]*?)\s*\}\}/u';

    /**
     * The display value of each patient placeholder; null when the patient has none. Load `identifiers` first.
     *
     * @return array<string, string|null>
     */
    public static function values(Patient $patient): array
    {
        $of = fn (IdentifierType $type): ?PatientIdentifier => $patient->identifiers
            ->filter(fn (PatientIdentifier $i): bool => $i->type === $type)->sortByDesc('created_at')->first();
        $name = trim($patient->full_name);

        return [
            'patient_name' => $name === '' ? null : $name,
            'patient_national_id' => $of(IdentifierType::NationalId)?->value,
            'patient_mobile' => PatientMasks::mobile($of(IdentifierType::Mobile)?->value),
            'patient_age' => $patient->age === null ? null : (string) (int) $patient->age,
            'medical_record_number' => $of(IdentifierType::MedicalFileNo)?->value,
        ];
    }

    /**
     * 422 `placeholder_missing` (`details.placeholder`) when a block uses a required placeholder the patient has no
     * value for. Names only: the message never holds a value.
     *
     * @param  list<array<string, mixed>>  $blocks
     * @param  array<string, string|null>  $values
     */
    public static function assertRequiredPresent(array $blocks, array $values): void
    {
        foreach ($blocks as $block) {
            foreach (['body_ar', 'body_en'] as $lang) {
                preg_match_all(self::PATTERN, (string) ($block[$lang] ?? ''), $m);
                foreach ($m[1] as $name) {
                    if (in_array($name, self::REQUIRED, true) && ($values[$name] ?? null) === null) {
                        throw new ApiException(422, 'placeholder_missing', 'بيانات المريض المطلوبة في نص الإقرار غير مكتملة.', ['placeholder' => $name]);
                    }
                }
            }
        }
    }

    /**
     * The blocks with the patient placeholders filled, and each line that holds one without a value removed.
     *
     * @param  list<array<string, mixed>>  $blocks
     * @param  array<string, string|null>  $values
     * @return list<array<string, mixed>>
     */
    public static function apply(array $blocks, array $values): array
    {
        return array_map(function (array $block) use ($values): array {
            foreach (['body_ar', 'body_en'] as $lang) {
                if (is_string($block[$lang] ?? null)) {
                    $block[$lang] = self::fill($block[$lang], $values);
                }
            }

            return $block;
        }, $blocks);
    }

    /** @param array<string, string|null> $values */
    public static function fill(string $text, array $values): string
    {
        $names = [...self::REQUIRED, ...self::OPTIONAL];
        $lines = [];
        $removed = false;
        foreach (explode("\n", $text) as $line) {
            $missing = false;
            $filled = (string) preg_replace_callback(self::PATTERN, function (array $m) use ($values, $names, &$missing): string {
                if (! in_array($m[1], $names, true)) {
                    return $m[0];
                }
                $value = $values[$m[1]] ?? null;
                if ($value === null || trim($value) === '') {
                    $missing = true;

                    return '';
                }

                return $value;
            }, $line);
            if ($missing) {
                $removed = true;
            } else {
                $lines[] = $filled;
            }
        }
        $text = implode("\n", $lines);
        if (! $removed) {
            return $text;
        }

        // A removed line leaves no gap: blank runs collapse to one paragraph break, and none at either end.
        return trim((string) preg_replace("/\n{3,}/", "\n\n", $text), "\n");
    }
}
