<?php

declare(strict_types=1);

namespace App\Modules\Consent\Library;

use App\Modules\Consent\Enums\TemplateKind;
use App\Support\Api\FieldErrors;

/**
 * Template-defined form fields (docs/dental-consent-template-format.md, `@field`): the tick boxes and blanks of the
 * client's paper forms, declared by a procedure template and answered by the doctor for each procedure of a consent.
 *
 * A definition, as stored on `template_versions.fields` and served by the library API:
 * `{key, type, label_ar, label_en, required, other, options: [{key, label_ar, label_en}]}`, where `type` is
 * `checkboxes` (several options), `choice` (one option) or `text`, and `other` adds an «أخرى / Other» free text.
 *
 * An answer, as sent in `procedures.*.fields` and stored on `consent_procedures.fields` (docs/dental-consent-api.md §8):
 * checkboxes `{options: [key…], other: ?string}` (or just the list), choice `{option: ?key, other: ?string}` (or just
 * the key), text a string. Unanswered fields are left out.
 *
 * @phpstan-type FieldOption array{key: string, label_ar: string, label_en: string}
 * @phpstan-type FieldDefinition array{key: string, type: string, label_ar: string, label_en: string, required: bool, other: bool, options: list<FieldOption>}
 */
final class TemplateFields
{
    public const TYPES = ['checkboxes', 'choice', 'text'];

    /** The template kinds that may declare fields: a procedure's (answered per procedure) and a general consent's. */
    public const KINDS = [TemplateKind::Procedure, TemplateKind::General];

    public const KEY_PATTERN = '/^[a-z][a-z0-9_]{0,39}$/';

    public const MAX_FIELDS = 12;

    public const MAX_OPTIONS = 20;

    public const LABEL_MAX = 120;

    public const OTHER_MAX = 80;

    public const TEXT_MAX = 120;

    /** Option keys that would read as the «Other» entry. */
    public const RESERVED_OPTION_KEYS = ['other'];

    /**
     * Stored definitions in the documented key order (jsonb keeps its own), for the API and the content hash.
     *
     * @param  array<int, mixed>|null  $stored
     * @return list<FieldDefinition>
     */
    public static function definitions(?array $stored): array
    {
        $out = [];
        foreach ($stored ?? [] as $d) {
            $d = (array) $d;
            $out[] = [
                'key' => (string) ($d['key'] ?? ''),
                'type' => (string) ($d['type'] ?? 'text'),
                'label_ar' => (string) ($d['label_ar'] ?? ''),
                'label_en' => (string) ($d['label_en'] ?? ''),
                'required' => ($d['required'] ?? false) === true,
                'other' => ($d['other'] ?? false) === true,
                'options' => array_values(array_map(fn (mixed $o): array => [
                    'key' => (string) (((array) $o)['key'] ?? ''),
                    'label_ar' => (string) (((array) $o)['label_ar'] ?? ''),
                    'label_en' => (string) (((array) $o)['label_en'] ?? ''),
                ], (array) ($d['options'] ?? []))),
            ];
        }

        return $out;
    }

    /**
     * Checks the doctor's answers for one procedure against its version's fields and returns them normalised (options
     * in the template's order, texts trimmed, unanswered fields left out). Problems are added to [errors] under
     * `{path}.{key}` (or `{path}` itself for a malformed body).
     *
     * @param  array<int, mixed>|null  $definitions  as stored on the version
     * @return array<string, mixed>
     */
    public static function answers(?array $definitions, mixed $values, string $path, FieldErrors $errors): array
    {
        $definitions = self::definitions($definitions);
        if ($values === null || $values === []) {
            $values = [];
        } elseif (! is_array($values) || array_is_list($values)) {
            $errors->add($path, 'fields_invalid', 'حقول النموذج تُرسل كائنًا: {"المفتاح": القيمة}.');

            return [];
        }
        $byKey = [];
        foreach ($definitions as $d) {
            $byKey[(string) $d['key']] = $d;
        }
        foreach (array_keys($values) as $key) {
            if (! isset($byKey[(string) $key])) {
                $errors->add("{$path}.{$key}", 'unknown_field', "الحقل «{$key}» غير موجود في هذا النموذج.");
            }
        }

        $out = [];
        foreach ($byKey as $key => $d) {
            $field = "{$path}.{$key}";
            $answer = match ($d['type']) {
                'text' => self::text($values[$key] ?? null, $field, $errors),
                'choice' => self::choice($d, $values[$key] ?? null, $field, $errors),
                default => self::checkboxes($d, $values[$key] ?? null, $field, $errors),
            };
            if ($answer === null) {
                if ($d['required'] && ! array_key_exists($field, self::errorFields($errors))) {
                    $errors->add($field, 'field_required', "«{$d['label_ar']}» مطلوب.");
                }

                continue;
            }
            $out[$key] = $answer;
        }

        return $out;
    }

    /**
     * The self-contained form of a procedure's fields for the document header: every field of the version, every option
     * with `checked`, the Other text and the text value. Answers for fields or options the version no longer has are
     * ignored.
     *
     * @param  array<int, mixed>|null  $definitions  as stored on the version
     * @param  array<string, mixed>|null  $answers
     * @return list<array{key: string, type: string, label_ar: string, label_en: string, options: list<array{key: string, label_ar: string, label_en: string, checked: bool}>, other: string|null, text: string|null}>
     */
    public static function resolve(?array $definitions, ?array $answers): array
    {
        $out = [];
        foreach (self::definitions($definitions) as $d) {
            $key = (string) $d['key'];
            $answer = ($answers ?? [])[$key] ?? null;
            $chosen = [];
            $other = null;
            $text = null;
            if ($d['type'] === 'text') {
                $text = is_string($answer) && $answer !== '' ? $answer : null;
            } elseif (is_array($answer)) {
                $chosen = $d['type'] === 'choice'
                    ? (is_string($answer['option'] ?? null) ? [$answer['option']] : [])
                    : array_values(array_filter((array) ($answer['options'] ?? []), 'is_string'));
                $other = $d['other'] && is_string($answer['other'] ?? null) && $answer['other'] !== '' ? $answer['other'] : null;
            }
            $out[] = [
                'key' => $key,
                'type' => (string) $d['type'],
                'label_ar' => (string) $d['label_ar'],
                'label_en' => (string) $d['label_en'],
                'options' => array_map(fn (array $o): array => [
                    'key' => (string) $o['key'], 'label_ar' => (string) $o['label_ar'], 'label_en' => (string) $o['label_en'],
                    'checked' => in_array($o['key'], $chosen, true),
                ], $d['options']),
                'other' => $other,
                'text' => $text,
            ];
        }

        return $out;
    }

    private static function text(mixed $value, string $field, FieldErrors $errors): ?string
    {
        if ($value === null) {
            return null;
        }
        if (! is_string($value)) {
            $errors->add($field, 'answer_invalid', 'هذا الحقل نصي: أرسل نصًا.');

            return null;
        }
        $value = trim($value);
        if (mb_strlen($value) > self::TEXT_MAX) {
            $errors->add($field, 'answer_too_long', 'النص أطول من '.self::TEXT_MAX.' حرفًا.');

            return null;
        }

        return $value === '' ? null : $value;
    }

    /**
     * @param  array<string, mixed>  $d
     * @return array{option: string|null, other: string|null}|null
     */
    private static function choice(array $d, mixed $value, string $field, FieldErrors $errors): ?array
    {
        if ($value === null) {
            return null;
        }
        if (is_string($value)) {
            $value = ['option' => $value];
        }
        if (! is_array($value) || array_is_list($value) || array_diff(array_keys($value), ['option', 'other']) !== []) {
            $errors->add($field, 'answer_invalid', 'اختيار واحد: {"option": "المفتاح"} أو {"other": "نص"}.');

            return null;
        }
        $option = $value['option'] ?? null;
        if ($option !== null && (! is_string($option) || ! in_array($option, self::optionKeys($d), true))) {
            $errors->add("{$field}.option", 'unknown_option', 'هذا الخيار غير موجود في الحقل.');

            return null;
        }
        $other = self::other($d, $value['other'] ?? null, "{$field}.other", $errors);
        if ($other === false) {
            return null;
        }
        if ($option !== null && $other !== null) {
            $errors->add($field, 'one_choice_only', 'اختر خيارًا واحدًا أو اكتب «أخرى»، لا الاثنين.');

            return null;
        }

        return $option === null && $other === null ? null : ['option' => $option, 'other' => $other];
    }

    /**
     * @param  array<string, mixed>  $d
     * @return array{options: list<string>, other: string|null}|null
     */
    private static function checkboxes(array $d, mixed $value, string $field, FieldErrors $errors): ?array
    {
        if ($value === null) {
            return null;
        }
        if (is_array($value) && array_is_list($value)) {
            $value = ['options' => $value];
        }
        if (! is_array($value) || array_diff(array_keys($value), ['options', 'other']) !== []) {
            $errors->add($field, 'answer_invalid', 'خيارات متعددة: {"options": ["المفتاح"…], "other": "نص"}.');

            return null;
        }
        $given = $value['options'] ?? [];
        if (! is_array($given) || ! array_is_list($given)) {
            $errors->add("{$field}.options", 'answer_invalid', 'الخيارات تُرسل قائمةً من المفاتيح.');

            return null;
        }
        $known = self::optionKeys($d);
        foreach ($given as $i => $option) {
            if (! is_string($option) || ! in_array($option, $known, true)) {
                $errors->add("{$field}.options.{$i}", 'unknown_option', 'هذا الخيار غير موجود في الحقل.');

                return null;
            }
        }
        $other = self::other($d, $value['other'] ?? null, "{$field}.other", $errors);
        if ($other === false) {
            return null;
        }
        // In the template's order, each once.
        $options = array_values(array_filter($known, fn (string $k): bool => in_array($k, $given, true)));

        return $options === [] && $other === null ? null : ['options' => $options, 'other' => $other];
    }

    /**
     * The Other text: null when empty, false when refused.
     *
     * @param  array<string, mixed>  $d
     */
    private static function other(array $d, mixed $value, string $field, FieldErrors $errors): string|false|null
    {
        if ($value === null) {
            return null;
        }
        if (! is_string($value)) {
            $errors->add($field, 'answer_invalid', 'نص «أخرى» يُرسل نصًا.');

            return false;
        }
        $value = trim($value);
        if ($value === '') {
            return null;
        }
        if (($d['other'] ?? false) !== true) {
            $errors->add($field, 'other_not_allowed', 'هذا الحقل لا يقبل «أخرى».');

            return false;
        }
        if (mb_strlen($value) > self::OTHER_MAX) {
            $errors->add($field, 'other_too_long', 'نص «أخرى» أطول من '.self::OTHER_MAX.' حرفًا.');

            return false;
        }

        return $value;
    }

    /**
     * @param  array<string, mixed>  $d
     * @return list<string>
     */
    private static function optionKeys(array $d): array
    {
        return array_values(array_map(fn (array $o): string => (string) $o['key'], (array) ($d['options'] ?? [])));
    }

    /** @return array<string, true> The fields that already have an error, so `required` isn't reported on top. */
    private static function errorFields(FieldErrors $errors): array
    {
        $out = [];
        foreach ($errors->fields() as $f) {
            $out[$f] = true;
            // An error on a part of the field (`….options.0`) counts for the field.
            $parts = explode('.', $f);
            while (count($parts) > 1) {
                array_pop($parts);
                $out[implode('.', $parts)] = true;
            }
        }

        return $out;
    }
}
