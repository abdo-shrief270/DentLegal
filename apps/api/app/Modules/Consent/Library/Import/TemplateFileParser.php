<?php

declare(strict_types=1);

namespace App\Modules\Consent\Library\Import;

use App\Modules\Consent\Enums\EditPolicy;
use App\Modules\Consent\Enums\LanguageLayout;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Library\ContentRules;
use App\Modules\Consent\Library\SectionData;
use App\Modules\Consent\Library\TemplateFields;
use BackedEnum;

/**
 * Reads one template file in the format of docs/dental-consent-template-format.md and checks it, reporting every
 * problem with its line number. It never touches the database: codes are resolved by the TemplateImporter.
 */
final class TemplateFileParser
{
    public const MAX_BYTES = 262144;

    private const TEMPLATE_KEYS = ['code', 'kind', 'specialty', 'procedure', 'title_ar', 'title_en', 'layout', 'selectable'];

    private const SECTION_KEYS = ['type', 'condition', 'dedupe_key', 'edit_policy', 'mandatory', 'review_on_change'];

    /** `option` may repeat; every other key once. */
    private const FIELD_KEYS = ['key', 'type', 'label_ar', 'label_en', 'required', 'other', 'option'];

    public function parse(string $text, ImportReport $report): ?ParsedTemplate
    {
        if (strlen($text) > self::MAX_BYTES) {
            $report->error(1, 'حجم الملف أكبر من '.(self::MAX_BYTES / 1024).' كيلوبايت.');

            return null;
        }
        if (! mb_check_encoding($text, 'UTF-8')) {
            $report->error(1, 'الملف ليس نصًا بترميز UTF-8.');

            return null;
        }
        $text = str_replace(["\r\n", "\r"], "\n", preg_replace('/^\x{FEFF}/u', '', $text) ?? $text);
        $lines = explode("\n", $text);

        /** @var array{line: int, keys: array<string, array{0: string, 1: int}>}|null $template */
        $template = null;
        /** @var list<array{line: int, keys: array<string, array{0: string, 1: int}>, bodies: array<string, array{0: list<string>, 1: int}>}> $sections */
        $sections = [];
        /** @var list<array{line: int, keys: array<string, array{0: string, 1: int}>, options: list<array{0: string, 1: int}>}> $fields */
        $fields = [];
        $current = 'template'; // the block whose header lines are being read: template, section or field
        $inBody = null; // the language whose text is being read, or null in a header
        $complainedNoTemplate = false;

        foreach ($lines as $i => $raw) {
            $no = $i + 1;
            $line = rtrim($raw);
            $marker = trim($line);

            if ($marker === '@template') {
                if ($template !== null || $sections !== [] || $fields !== []) {
                    $report->error($no, 'يُسمح بـ @template واحد فقط في كل ملف، في أوله.');
                } else {
                    $template = ['line' => $no, 'keys' => []];
                }
                $inBody = null;

                continue;
            }
            if ($marker === '@section') {
                if ($template === null && ! $complainedNoTemplate) {
                    $report->error($no, 'يجب أن يبدأ الملف بـ @template.');
                    $complainedNoTemplate = true;
                }
                $sections[] = ['line' => $no, 'keys' => [], 'bodies' => []];
                $current = 'section';
                $inBody = null;

                continue;
            }
            if ($marker === '@field') {
                if ($template === null && ! $complainedNoTemplate) {
                    $report->error($no, 'يجب أن يبدأ الملف بـ @template.');
                    $complainedNoTemplate = true;
                }
                $fields[] = ['line' => $no, 'keys' => [], 'options' => []];
                $current = 'field';
                $inBody = null;

                continue;
            }
            if ($marker === '[ar]' || $marker === '[en]') {
                $lang = substr($marker, 1, 2);
                $last = array_key_last($sections);
                if ($last === null || $current !== 'section') {
                    $report->error($no, "{$marker} مكانه داخل @section.");
                    $inBody = null;
                } elseif (isset($sections[$last]['bodies'][$lang])) {
                    $report->error($no, "لهذا القسم نص {$marker} بالفعل.");
                    $inBody = null;
                } else {
                    $sections[$last]['bodies'][$lang] = [[], $no + 1];
                    $inBody = $lang;
                }

                continue;
            }
            if ($inBody !== null) {
                $last = array_key_last($sections);
                if ($last !== null) {
                    $sections[$last]['bodies'][$inBody][0][] = $line;
                }

                continue;
            }
            if ($marker === '' || str_starts_with($marker, '#')) {
                continue;
            }
            if ($template === null && $sections === [] && $fields === []) {
                if (! $complainedNoTemplate) {
                    $report->error($no, 'يجب أن يبدأ الملف بـ @template.');
                    $complainedNoTemplate = true;
                }

                continue;
            }
            if (preg_match('/^([a-z_]+)\s*:\s*(.*)$/u', $marker, $m) !== 1) {
                $report->error($no, 'المتوقع «key: value» أو [ar] أو [en] أو @section أو @field.');

                continue;
            }
            [$key, $value] = [$m[1], trim($m[2])];
            $last = array_key_last($sections);
            $allowed = match ($current) {
                'section' => self::SECTION_KEYS,
                'field' => self::FIELD_KEYS,
                default => self::TEMPLATE_KEYS,
            };
            if (! in_array($key, $allowed, true)) {
                $report->error($no, "المفتاح «{$key}» غير معروف هنا؛ المسموح: ".implode('، ', $allowed).'.');

                continue;
            }
            if ($current === 'field') {
                $f = (int) array_key_last($fields);
                if ($key === 'option') {
                    $fields[$f]['options'][] = [$value, $no];
                } elseif (isset($fields[$f]['keys'][$key])) {
                    $report->error($no, "«{$key}» مكرر.");
                } else {
                    $fields[$f]['keys'][$key] = [$value, $no];
                }
            } elseif ($last === null) {
                if (isset($template['keys'][$key])) {
                    $report->error($no, "«{$key}» مكرر.");
                } else {
                    $template['keys'][$key] = [$value, $no];
                }
            } else {
                if (isset($sections[$last]['keys'][$key])) {
                    $report->error($no, "«{$key}» مكرر.");
                } else {
                    $sections[$last]['keys'][$key] = [$value, $no];
                }
            }
        }

        if ($template === null) {
            if (! $complainedNoTemplate) {
                $report->error(1, 'يجب أن يبدأ الملف بـ @template.');
            }

            return null;
        }

        return $this->build($template, $sections, $fields, count($lines), $report);
    }

    /**
     * @param  array{line: int, keys: array<string, array{0: string, 1: int}>}  $template
     * @param  list<array{line: int, keys: array<string, array{0: string, 1: int}>, bodies: array<string, array{0: list<string>, 1: int}>}>  $rawSections
     * @param  list<array{line: int, keys: array<string, array{0: string, 1: int}>, options: list<array{0: string, 1: int}>}>  $rawFields
     */
    private function build(array $template, array $rawSections, array $rawFields, int $lastLine, ImportReport $report): ?ParsedTemplate
    {
        $keys = $template['keys'];
        $at = fn (string $key): int => $keys[$key][1] ?? $template['line'];
        $value = fn (string $key): ?string => isset($keys[$key]) && $keys[$key][0] !== '' && $keys[$key][0] !== '-' ? $keys[$key][0] : null;
        $errorsBefore = count($report->errors);

        foreach (['code', 'kind', 'title_ar', 'title_en'] as $required) {
            if ($value($required) === null) {
                $report->error($template['line'], "@template يحتاج إلى «{$required}».");
            }
        }
        $code = $value('code') ?? '';
        if ($code !== '' && preg_match('/^[A-Z0-9][A-Z0-9._-]{1,79}$/', $code) !== 1) {
            $report->error($at('code'), 'الرمز من 2 إلى 80 حرفًا: حروف لاتينية كبيرة وأرقام و«.» و«_» و«-».');
        }
        $kind = $value('kind') === null ? null : $this->enum(TemplateKind::class, $value('kind'), 'kind', $at('kind'), $report);
        $specialty = $value('specialty');
        if ($specialty !== null && preg_match('/^[a-z0-9][a-z0-9_.-]{1,39}$/', $specialty) !== 1) {
            $report->error($at('specialty'), 'التخصص يُكتب برمزه، مثل «endodontics».');
        }
        $procedure = $value('procedure');
        if ($procedure !== null && preg_match('/^[A-Z0-9][A-Z0-9._-]{1,59}$/', $procedure) !== 1) {
            $report->error($at('procedure'), 'الإجراء يُكتب برمزه، مثل «ENDO-RCT».');
        }
        if ($kind === TemplateKind::Procedure && $specialty === null) {
            $report->error($template['line'], 'نموذج الإجراء يحتاج إلى «specialty».');
        }
        foreach (['title_ar' => 200, 'title_en' => 200] as $key => $max) {
            if (mb_strlen($value($key) ?? '') > $max) {
                $report->error($at($key), "«{$key}» أطول من {$max} حرفًا.");
            }
        }
        if (($value('title_ar') !== null) && preg_match('/\p{Arabic}/u', (string) $value('title_ar')) !== 1) {
            $report->error($at('title_ar'), 'العنوان العربي لا يحتوي على حروف عربية.');
        }
        $layout = $value('layout') === null ? LanguageLayout::SideBySide : $this->enum(LanguageLayout::class, $value('layout'), 'layout', $at('layout'), $report);
        $selectable = $value('selectable') === null ? ! ($kind?->neverSelectable() ?? false) : $this->bool($value('selectable'), 'selectable', $at('selectable'), $report);

        if ($kind !== null) {
            foreach (ContentRules::template($kind, $code, $value('title_ar') ?? '', $value('title_en') ?? '', (bool) $selectable, $procedure !== null) as $problem) {
                $line = match ($problem['field']) {
                    'selectable' => $at('selectable') === $template['line'] ? $at('kind') : $at('selectable'),
                    'procedure' => $at('procedure') === $template['line'] ? $at('kind') : $at('procedure'),
                    default => $at('kind'),
                };
                $report->error($line, $problem['message']);
            }
        }

        if ($rawSections === []) {
            $report->error($lastLine, 'النموذج يحتاج إلى @section واحد على الأقل.');
        }
        $sections = [];
        foreach ($rawSections as $raw) {
            $section = $this->section($raw, $kind, $report);
            if ($section !== null) {
                $sections[] = $section;
            }
        }

        if ($rawFields !== [] && $kind !== null && ! in_array($kind, TemplateFields::KINDS, true)) {
            $report->error($rawFields[0]['line'], '@field للنماذج من النوع procedure أو general فقط: يملؤه الطبيب لكل إجراء أو للإقرار العام.');
        }
        if (count($rawFields) > TemplateFields::MAX_FIELDS) {
            $report->error($rawFields[TemplateFields::MAX_FIELDS]['line'], 'النموذج يقبل '.TemplateFields::MAX_FIELDS.' حقلًا على الأكثر.');
        }
        $fields = [];
        $seen = [];
        foreach ($rawFields as $raw) {
            $field = $this->field($raw, $report);
            if ($field === null) {
                continue;
            }
            if (isset($seen[$field['key']])) {
                $report->error($raw['keys']['key'][1] ?? $raw['line'], "الحقل «{$field['key']}» مكرر في هذا النموذج.");

                continue;
            }
            $seen[$field['key']] = true;
            $fields[] = $field;
        }

        if (count($report->errors) > $errorsBefore || $kind === null || $layout === null || $selectable === null) {
            return null;
        }

        return new ParsedTemplate(
            $code, $kind, $specialty, $procedure, (string) $value('title_ar'), (string) $value('title_en'), $layout, $selectable, $sections,
            array_map(fn (array $k): int => $k[1], $keys) + ['@template' => $template['line']],
            $fields,
        );
    }

    /** @param array{line: int, keys: array<string, array{0: string, 1: int}>, bodies: array<string, array{0: list<string>, 1: int}>} $raw */
    private function section(array $raw, ?TemplateKind $kind, ImportReport $report): ?SectionData
    {
        $keys = $raw['keys'];
        $at = fn (string $key): int => $keys[$key][1] ?? $raw['line'];
        $value = fn (string $key): ?string => isset($keys[$key]) && $keys[$key][0] !== '' && $keys[$key][0] !== '-' ? $keys[$key][0] : null;
        $before = count($report->errors);

        if ($value('type') === null) {
            $report->error($raw['line'], '@section يحتاج إلى «type».');
        }
        $type = $value('type') === null ? null : $this->enum(SectionType::class, $value('type'), 'type', $at('type'), $report);
        $condition = $value('condition') === null ? SectionCondition::Always : $this->enum(SectionCondition::class, $value('condition'), 'condition', $at('condition'), $report);
        $policy = $value('edit_policy') === null ? EditPolicy::Locked : $this->enum(EditPolicy::class, $value('edit_policy'), 'edit_policy', $at('edit_policy'), $report);
        $mandatory = $value('mandatory') === null ? false : $this->bool($value('mandatory'), 'mandatory', $at('mandatory'), $report);
        $review = $value('review_on_change') === null ? false : $this->bool($value('review_on_change'), 'review_on_change', $at('review_on_change'), $report);
        $dedupe = $value('dedupe_key');
        if ($dedupe !== null && preg_match('/^[a-z0-9][a-z0-9._-]{0,79}$/', $dedupe) !== 1) {
            $report->error($at('dedupe_key'), 'dedupe_key حتى 80 حرفًا: حروف لاتينية صغيرة وأرقام و«.» و«_» و«-».');
        }

        $bodies = [];
        foreach (['ar', 'en'] as $lang) {
            if (! isset($raw['bodies'][$lang])) {
                $report->error($raw['line'], "@section يحتاج إلى نص [{$lang}].");

                continue;
            }
            [$lines, $first] = $raw['bodies'][$lang];
            // Blank lines around the text don't count; keep the file line of the first line that does.
            while ($lines !== [] && trim($lines[0]) === '') {
                array_shift($lines);
                $first++;
            }
            while ($lines !== [] && trim($lines[array_key_last($lines)]) === '') {
                array_pop($lines);
            }
            $body = implode("\n", $lines);
            $checks = ContentRules::body($body, $lang);
            foreach ($checks['errors'] as $e) {
                $report->error($body === '' ? $raw['bodies'][$lang][1] - 1 : $first + $e['line'], $e['message']);
            }
            foreach ($checks['warnings'] as $w) {
                $report->warning($first + $w['line'], $w['message']);
            }
            $bodies[$lang] = $body;
        }

        if ($kind !== null && $type !== null && $condition !== null && isset($bodies['ar'], $bodies['en'])) {
            $rules = ContentRules::section($kind, $type, $condition, $bodies['ar'], $bodies['en']);
            foreach ($rules['errors'] as $e) {
                $report->error($at('condition') === $raw['line'] ? $at('type') : $at('condition'), $e['message']);
            }
            foreach ($rules['warnings'] as $message) {
                $report->warning($raw['line'], $message);
            }
            if (ContentRules::placeholdersIn($bodies['ar']) !== ContentRules::placeholdersIn($bodies['en'])) {
                $report->warning($raw['line'], 'النصان العربي والإنجليزي يستخدمان حقولًا مختلفة.');
            }
        }

        if (count($report->errors) > $before || $type === null || $condition === null || $policy === null || $mandatory === null || $review === null) {
            return null;
        }

        return new SectionData($type, $condition, $dedupe, $policy, $mandatory, $review, $bodies['ar'], $bodies['en']);
    }

    /**
     * One `@field` block, checked; null when it has any error.
     *
     * @param  array{line: int, keys: array<string, array{0: string, 1: int}>, options: list<array{0: string, 1: int}>}  $raw
     * @return array{key: string, type: string, label_ar: string, label_en: string, required: bool, other: bool, options: list<array{key: string, label_ar: string, label_en: string}>}|null
     */
    private function field(array $raw, ImportReport $report): ?array
    {
        $keys = $raw['keys'];
        $at = fn (string $key): int => $keys[$key][1] ?? $raw['line'];
        $value = fn (string $key): ?string => isset($keys[$key]) && $keys[$key][0] !== '' && $keys[$key][0] !== '-' ? $keys[$key][0] : null;
        $before = count($report->errors);

        foreach (['key', 'type', 'label_ar', 'label_en'] as $required) {
            if ($value($required) === null) {
                $report->error($raw['line'], "@field يحتاج إلى «{$required}».");
            }
        }
        $key = (string) $value('key');
        if ($key !== '' && preg_match(TemplateFields::KEY_PATTERN, $key) !== 1) {
            $report->error($at('key'), 'مفتاح الحقل حتى 40 حرفًا: يبدأ بحرف لاتيني صغير، ثم حروف لاتينية صغيرة وأرقام و«_».');
        }
        $type = $value('type');
        if ($type !== null && ! in_array($type, TemplateFields::TYPES, true)) {
            $report->error($at('type'), '«type» يجب أن يكون أحد: '.implode('، ', TemplateFields::TYPES).'.');
            $type = null;
        }
        foreach (['label_ar' => 'ar', 'label_en' => 'en'] as $k => $lang) {
            if ($value($k) !== null) {
                foreach (ContentRules::label((string) $value($k), $lang, TemplateFields::LABEL_MAX) as $e) {
                    $report->error($at($k), $e['message']);
                }
            }
        }
        $required = $value('required') === null ? false : $this->bool($value('required'), 'required', $at('required'), $report);
        $other = $value('other') === null ? false : $this->bool($value('other'), 'other', $at('other'), $report);

        $options = [];
        $seenKeys = [];
        $seenLabels = ['ar' => [], 'en' => []];
        foreach ($raw['options'] as [$text, $line]) {
            $parts = array_map(trim(...), explode('|', $text));
            if (count($parts) !== 3) {
                $report->error($line, 'الخيار يُكتب هكذا: «option: key | العنوان العربي | English label».');

                continue;
            }
            [$optionKey, $labelAr, $labelEn] = $parts;
            $ok = true;
            if (preg_match(TemplateFields::KEY_PATTERN, $optionKey) !== 1 || in_array($optionKey, TemplateFields::RESERVED_OPTION_KEYS, true)) {
                $report->error($line, 'مفتاح الخيار حتى 40 حرفًا: يبدأ بحرف لاتيني صغير، ثم حروف لاتينية صغيرة وأرقام و«_»، وليس «other» (استخدم other: yes).');
                $ok = false;
            } elseif (isset($seenKeys[$optionKey])) {
                $report->error($line, "الخيار «{$optionKey}» مكرر في هذا الحقل.");
                $ok = false;
            }
            foreach (['ar' => $labelAr, 'en' => $labelEn] as $lang => $label) {
                foreach (ContentRules::label($label, $lang, TemplateFields::LABEL_MAX) as $e) {
                    $report->error($line, $e['message']);
                    $ok = false;
                }
                if ($label !== '' && isset($seenLabels[$lang][mb_strtolower($label)])) {
                    $report->error($line, "العنوان «{$label}» مكرر في هذا الحقل.");
                    $ok = false;
                }
                $seenLabels[$lang][mb_strtolower($label)] = true;
            }
            $seenKeys[$optionKey] = true;
            if ($ok) {
                $options[] = ['key' => $optionKey, 'label_ar' => $labelAr, 'label_en' => $labelEn];
            }
        }
        if (count($raw['options']) > TemplateFields::MAX_OPTIONS) {
            $report->error($raw['options'][TemplateFields::MAX_OPTIONS][1], 'الحقل يقبل '.TemplateFields::MAX_OPTIONS.' خيارًا على الأكثر.');
        }
        if ($type === 'text') {
            if ($raw['options'] !== []) {
                $report->error($raw['options'][0][1], 'الحقل النصي (text) لا خيارات له.');
            }
            if ($other === true) {
                $report->error($at('other'), 'الحقل النصي (text) لا يقبل «other».');
            }
        } elseif ($type === 'checkboxes' && $raw['options'] === []) {
            $report->error($raw['line'], 'حقل checkboxes يحتاج إلى خيار واحد على الأقل («option: …»).');
        } elseif ($type === 'choice' && count($raw['options']) + ($other === true ? 1 : 0) < 2) {
            $report->error($raw['line'], 'حقل choice يحتاج إلى خيارين على الأقل (أو خيار و«other: yes»).');
        }

        if (count($report->errors) > $before || $type === null || $required === null || $other === null) {
            return null;
        }

        return [
            'key' => $key, 'type' => $type, 'label_ar' => (string) $value('label_ar'), 'label_en' => (string) $value('label_en'),
            'required' => $required, 'other' => $other, 'options' => $options,
        ];
    }

    /**
     * @template T of BackedEnum
     *
     * @param  class-string<T>  $enum
     * @return T|null
     */
    private function enum(string $enum, ?string $value, string $key, int $line, ImportReport $report): ?BackedEnum
    {
        $case = $value === null ? null : $enum::tryFrom($value);
        if ($case === null) {
            $allowed = implode('، ', array_map(fn (BackedEnum $c): string => (string) $c->value, $enum::cases()));
            $report->error($line, "«{$key}» يجب أن يكون أحد: {$allowed}.");
        }

        return $case;
    }

    private function bool(?string $value, string $key, int $line, ImportReport $report): ?bool
    {
        return match (strtolower((string) $value)) {
            'yes', 'true' => true,
            'no', 'false' => false,
            default => (function () use ($key, $line, $report): ?bool {
                $report->error($line, "«{$key}» يجب أن يكون yes أو no.");

                return null;
            })(),
        };
    }
}
