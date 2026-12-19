<?php

declare(strict_types=1);

namespace App\Modules\Consent\Finalization;

/**
 * The template text subset (`**bold**`, `- ` bullets, paragraphs) as HTML for the final PDF (§12.2). Everything is
 * HTML-escaped first, so text can never add markup of its own; only the two marks above become tags.
 */
final class PdfMarkup
{
    public static function html(?string $text): string
    {
        $text = str_replace(["\r\n", "\r"], "\n", trim((string) $text));
        if ($text === '') {
            return '';
        }
        // Runs of lines: a run is a paragraph (lines joined by <br>) or a list (lines starting with "- ").
        $runs = [];
        $current = null;
        foreach (explode("\n", $text) as $line) {
            $line = trim($line);
            if ($line === '') {
                $current = null;

                continue;
            }
            $bullet = str_starts_with($line, '- ');
            $type = $bullet ? 'ul' : 'p';
            if ($current === null || $runs[$current]['type'] !== $type) {
                $runs[] = ['type' => $type, 'lines' => []];
                $current = array_key_last($runs);
            }
            $runs[$current]['lines'][] = self::inline($bullet ? substr($line, 2) : $line);
        }

        return implode('', array_map(fn (array $run): string => $run['type'] === 'ul'
            ? '<ul>'.implode('', array_map(fn (string $item): string => "<li>{$item}</li>", $run['lines'])).'</ul>'
            : '<p>'.implode('<br>', $run['lines']).'</p>', $runs));
    }

    private static function inline(string $line): string
    {
        $escaped = htmlspecialchars(trim($line), ENT_QUOTES | ENT_SUBSTITUTE | ENT_HTML5, 'UTF-8');

        return (string) preg_replace('/\*\*(.+?)\*\*/u', '<strong>$1</strong>', $escaped);
    }
}
