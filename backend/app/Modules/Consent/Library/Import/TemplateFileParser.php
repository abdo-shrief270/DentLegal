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

    public function parse(string $text, ImportReport $report): ?ParsedTemplate
    {
        if (strlen($text) > self::MAX_BYTES) {
            $report->error(1, 'The file is larger than '.(self::MAX_BYTES / 1024).' KB.');

            return null;
        }
        if (! mb_check_encoding($text, 'UTF-8')) {
            $report->error(1, 'The file is not UTF-8 text.');

            return null;
        }
        $text = str_replace(["\r\n", "\r"], "\n", preg_replace('/^\x{FEFF}/u', '', $text) ?? $text);
        $lines = explode("\n", $text);

        /** @var array{line: int, keys: array<string, array{0: string, 1: int}>}|null $template */
        $template = null;
        /** @var list<array{line: int, keys: array<string, array{0: string, 1: int}>, bodies: array<string, array{0: list<string>, 1: int}>}> $sections */
        $sections = [];
        $inBody = null; // the language whose text is being read, or null in a header
        $complainedNoTemplate = false;

        foreach ($lines as $i => $raw) {
            $no = $i + 1;
            $line = rtrim($raw);
            $marker = trim($line);

            if ($marker === '@template') {
                if ($template !== null || $sections !== []) {
                    $report->error($no, 'Only one @template per file, at the top.');
                } else {
                    $template = ['line' => $no, 'keys' => []];
                }
                $inBody = null;

                continue;
            }
            if ($marker === '@section') {
                if ($template === null && ! $complainedNoTemplate) {
                    $report->error($no, 'The file must start with @template.');
                    $complainedNoTemplate = true;
                }
                $sections[] = ['line' => $no, 'keys' => [], 'bodies' => []];
                $inBody = null;

                continue;
            }
            if ($marker === '[ar]' || $marker === '[en]') {
                $lang = substr($marker, 1, 2);
                $last = array_key_last($sections);
                if ($last === null) {
                    $report->error($no, "{$marker} belongs inside a @section.");
                    $inBody = null;
                } elseif (isset($sections[$last]['bodies'][$lang])) {
                    $report->error($no, "This section already has its {$marker} text.");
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
            if ($template === null && $sections === []) {
                if (! $complainedNoTemplate) {
                    $report->error($no, 'The file must start with @template.');
                    $complainedNoTemplate = true;
                }

                continue;
            }
            if (preg_match('/^([a-z_]+)\s*:\s*(.*)$/u', $marker, $m) !== 1) {
                $report->error($no, 'Expected "key: value", [ar], [en] or @section.');

                continue;
            }
            [$key, $value] = [$m[1], trim($m[2])];
            $last = array_key_last($sections);
            $allowed = $last === null ? self::TEMPLATE_KEYS : self::SECTION_KEYS;
            if (! in_array($key, $allowed, true)) {
                $report->error($no, "Unknown key \"{$key}\" here; allowed: ".implode(', ', $allowed).'.');

                continue;
            }
            if ($last === null) {
                if (isset($template['keys'][$key])) {
                    $report->error($no, "\"{$key}\" is given twice.");
                } else {
                    $template['keys'][$key] = [$value, $no];
                }
            } else {
                if (isset($sections[$last]['keys'][$key])) {
                    $report->error($no, "\"{$key}\" is given twice.");
                } else {
                    $sections[$last]['keys'][$key] = [$value, $no];
                }
            }
        }

        if ($template === null) {
            if (! $complainedNoTemplate) {
                $report->error(1, 'The file must start with @template.');
            }

            return null;
        }

        return $this->build($template, $sections, count($lines), $report);
    }

    /**
     * @param  array{line: int, keys: array<string, array{0: string, 1: int}>}  $template
     * @param  list<array{line: int, keys: array<string, array{0: string, 1: int}>, bodies: array<string, array{0: list<string>, 1: int}>}>  $rawSections
     */
    private function build(array $template, array $rawSections, int $lastLine, ImportReport $report): ?ParsedTemplate
    {
        $keys = $template['keys'];
        $at = fn (string $key): int => $keys[$key][1] ?? $template['line'];
        $value = fn (string $key): ?string => isset($keys[$key]) && $keys[$key][0] !== '' && $keys[$key][0] !== '-' ? $keys[$key][0] : null;
        $errorsBefore = count($report->errors);

        foreach (['code', 'kind', 'title_ar', 'title_en'] as $required) {
            if ($value($required) === null) {
                $report->error($template['line'], "@template needs \"{$required}\".");
            }
        }
        $code = $value('code') ?? '';
        if ($code !== '' && preg_match('/^[A-Z0-9][A-Z0-9._-]{1,79}$/', $code) !== 1) {
            $report->error($at('code'), 'The code is 2–80 characters: capital letters, digits, ".", "_" and "-".');
        }
        $kind = $value('kind') === null ? null : $this->enum(TemplateKind::class, $value('kind'), 'kind', $at('kind'), $report);
        $specialty = $value('specialty');
        if ($specialty !== null && preg_match('/^[a-z0-9][a-z0-9_.-]{1,39}$/', $specialty) !== 1) {
            $report->error($at('specialty'), 'The specialty is a specialty code such as "endodontics".');
        }
        $procedure = $value('procedure');
        if ($procedure !== null && preg_match('/^[A-Z0-9][A-Z0-9._-]{1,59}$/', $procedure) !== 1) {
            $report->error($at('procedure'), 'The procedure is a procedure code such as "ENDO-RCT".');
        }
        if ($kind === TemplateKind::Procedure && $specialty === null) {
            $report->error($template['line'], 'A procedure template needs "specialty".');
        }
        foreach (['title_ar' => 200, 'title_en' => 200] as $key => $max) {
            if (mb_strlen($value($key) ?? '') > $max) {
                $report->error($at($key), "\"{$key}\" is longer than {$max} characters.");
            }
        }
        if (($value('title_ar') !== null) && preg_match('/\p{Arabic}/u', (string) $value('title_ar')) !== 1) {
            $report->error($at('title_ar'), 'The Arabic title has no Arabic letters.');
        }
        $layout = $value('layout') === null ? LanguageLayout::SideBySide : $this->enum(LanguageLayout::class, $value('layout'), 'layout', $at('layout'), $report);
        $selectable = $value('selectable') === null ? $kind !== TemplateKind::Module : $this->bool($value('selectable'), 'selectable', $at('selectable'), $report);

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
            $report->error($lastLine, 'A template needs at least one @section.');
        }
        $sections = [];
        foreach ($rawSections as $raw) {
            $section = $this->section($raw, $kind, $report);
            if ($section !== null) {
                $sections[] = $section;
            }
        }

        if (count($report->errors) > $errorsBefore || $kind === null || $layout === null || $selectable === null) {
            return null;
        }

        return new ParsedTemplate(
            $code, $kind, $specialty, $procedure, (string) $value('title_ar'), (string) $value('title_en'), $layout, $selectable, $sections,
            array_map(fn (array $k): int => $k[1], $keys) + ['@template' => $template['line']],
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
            $report->error($raw['line'], '@section needs "type".');
        }
        $type = $value('type') === null ? null : $this->enum(SectionType::class, $value('type'), 'type', $at('type'), $report);
        $condition = $value('condition') === null ? SectionCondition::Always : $this->enum(SectionCondition::class, $value('condition'), 'condition', $at('condition'), $report);
        $policy = $value('edit_policy') === null ? EditPolicy::Locked : $this->enum(EditPolicy::class, $value('edit_policy'), 'edit_policy', $at('edit_policy'), $report);
        $mandatory = $value('mandatory') === null ? false : $this->bool($value('mandatory'), 'mandatory', $at('mandatory'), $report);
        $review = $value('review_on_change') === null ? false : $this->bool($value('review_on_change'), 'review_on_change', $at('review_on_change'), $report);
        $dedupe = $value('dedupe_key');
        if ($dedupe !== null && preg_match('/^[a-z0-9][a-z0-9._-]{0,79}$/', $dedupe) !== 1) {
            $report->error($at('dedupe_key'), 'The dedupe_key is up to 80 characters: small letters, digits, ".", "_" and "-".');
        }

        $bodies = [];
        foreach (['ar', 'en'] as $lang) {
            if (! isset($raw['bodies'][$lang])) {
                $report->error($raw['line'], "@section needs its [{$lang}] text.");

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
            foreach ($rules['errors'] as $message) {
                $report->error($at('condition') === $raw['line'] ? $at('type') : $at('condition'), $message);
            }
            foreach ($rules['warnings'] as $message) {
                $report->warning($raw['line'], $message);
            }
            if (ContentRules::placeholdersIn($bodies['ar']) !== ContentRules::placeholdersIn($bodies['en'])) {
                $report->warning($raw['line'], 'The Arabic and English texts use different placeholders.');
            }
        }

        if (count($report->errors) > $before || $type === null || $condition === null || $policy === null || $mandatory === null || $review === null) {
            return null;
        }

        return new SectionData($type, $condition, $dedupe, $policy, $mandatory, $review, $bodies['ar'], $bodies['en']);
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
            $allowed = implode(', ', array_map(fn (BackedEnum $c): string => (string) $c->value, $enum::cases()));
            $report->error($line, "\"{$key}\" must be one of: {$allowed}.");
        }

        return $case;
    }

    private function bool(?string $value, string $key, int $line, ImportReport $report): ?bool
    {
        return match (strtolower((string) $value)) {
            'yes', 'true' => true,
            'no', 'false' => false,
            default => (function () use ($key, $line, $report): ?bool {
                $report->error($line, "\"{$key}\" must be yes or no.");

                return null;
            })(),
        };
    }
}
