<?php

declare(strict_types=1);

namespace App\Modules\Pipeline\Support;

use App\Support\Api\FieldErrors;
use App\Support\Masking\PatternMasker;

/**
 * The «(…)» gaps of a draft: details the template needs and the file did not give (a tooth number, a date, a
 * finding). The model leaves them for the dentist; the dentist fills each one in the app, and only the gap changes,
 * never the surrounding text. A gap is addressed by the field it is in (`intro`, `sections.1.paragraphs.0`, …) and its
 * position in that field.
 */
final class DraftGaps
{
    public const PATTERN = '/\((?:…|\.{3})\)/u';

    public const MAX_VALUE = 300;

    private const CONTEXT = 60;

    /**
     * @param  array<string, mixed>  $content  the draft as shown (placeholders already filled)
     * @return list<array{field: string, index: int, before: string, after: string}>
     */
    public static function find(array $content): array
    {
        $gaps = [];
        foreach (self::fields($content) as $field => $text) {
            preg_match_all(self::PATTERN, $text, $matches, PREG_OFFSET_CAPTURE);
            foreach ($matches[0] as $index => [$marker, $offset]) {
                $gaps[] = [
                    'field' => $field,
                    'index' => $index,
                    'before' => self::tail(substr($text, 0, $offset)),
                    'after' => self::head(substr($text, $offset + strlen($marker))),
                ];
            }
        }

        return $gaps;
    }

    /**
     * Fills the given gaps in the stored content. Identifiers typed by the dentist (IDs, phones…) are masked like
     * the case facts.
     *
     * @param  array<string, mixed>  $content
     * @param  list<array{field: string, index: int, value: string}>  $fills
     * @return array<string, mixed>
     */
    public static function fill(array $content, array $fills, PatternMasker $masker): array
    {
        $fields = self::fields($content);
        $byField = [];
        foreach ($fills as $i => $fill) {
            $text = $fields[$fill['field']] ?? null;
            $count = $text === null ? 0 : preg_match_all(self::PATTERN, $text);
            if ($fill['index'] < 0 || $fill['index'] >= $count) {
                FieldErrors::fail("fills.{$i}", 'gap_not_found', 'هذه البيانات الناقصة لم تعد في المسودة. حدّث الصفحة وحاول مرة أخرى.');
            }
            $value = trim(preg_replace('/\s+/u', ' ', $fill['value']) ?? '');
            if ($value === '') {
                continue;
            }
            $byField[$fill['field']][$fill['index']] = $masker->mask($value)->text;
        }
        foreach ($byField as $field => $values) {
            $index = -1;
            $filled = preg_replace_callback(self::PATTERN, function (array $m) use (&$index, $values): string {
                $index++;

                return $values[$index] ?? $m[0];
            }, (string) $fields[$field]);
            self::set($content, $field, (string) $filled);
        }

        return $content;
    }

    /**
     * Every free-text field a gap can be in, keyed by its address.
     *
     * @param  array<string, mixed>  $content
     * @return array<string, string>
     */
    private static function fields(array $content): array
    {
        $fields = [];
        foreach (['title', 'addressee', 'salutation', 'closing'] as $key) {
            if (is_string($content[$key] ?? null)) {
                $fields[$key] = $content[$key];
            }
        }
        if (is_array($content['intro'] ?? null) && is_string($content['intro']['text'] ?? null)) {
            $fields['intro'] = $content['intro']['text'];
        }
        foreach (is_array($content['sections'] ?? null) ? $content['sections'] : [] as $s => $section) {
            foreach (is_array($section['paragraphs'] ?? null) ? $section['paragraphs'] : [] as $p => $paragraph) {
                if (is_string($paragraph['text'] ?? null)) {
                    $fields["sections.{$s}.paragraphs.{$p}"] = $paragraph['text'];
                }
            }
        }

        return $fields;
    }

    /** @param array<string, mixed> $content */
    private static function set(array &$content, string $field, string $text): void
    {
        if ($field === 'intro') {
            $content['intro']['text'] = $text;
        } elseif (preg_match('/^sections\.(\d+)\.paragraphs\.(\d+)$/', $field, $m) === 1) {
            $content['sections'][(int) $m[1]]['paragraphs'][(int) $m[2]]['text'] = $text;
        } else {
            $content[$field] = $text;
        }
    }

    private static function tail(string $text): string
    {
        $text = trim($text);

        return mb_strlen($text) > self::CONTEXT ? '…'.mb_substr($text, -self::CONTEXT) : $text;
    }

    private static function head(string $text): string
    {
        $text = trim($text);

        return mb_strlen($text) > self::CONTEXT ? mb_substr($text, 0, self::CONTEXT).'…' : $text;
    }
}
