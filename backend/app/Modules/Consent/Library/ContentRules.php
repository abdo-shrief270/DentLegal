<?php

declare(strict_types=1);

namespace App\Modules\Consent\Library;

use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\TemplateKind;

/**
 * The content rules of DENTAL_CONSENT_PLAN.md §6.1, §6.2 and §6.6, shared by the importer and the admin editor.
 *
 * Errors block saving; warnings are shown to the editor and never block. Body problems carry the 0-based line of the
 * body they were found on, so the importer can point at the exact line of the file.
 */
final class ContentRules
{
    /** The placeholders the wizard knows how to fill. */
    public const PLACEHOLDERS = ['tooth', 'area'];

    private const DIGIT = '[0-9\x{0660}-\x{0669}\x{06F0}-\x{06F9}]';

    /**
     * Problems with the template as a whole (its kind, code and titles).
     *
     * @return list<array{field: string, message: string}>
     */
    public static function template(TemplateKind $kind, string $code, string $titleAr, string $titleEn, bool $selectable, bool $hasProcedure): array
    {
        $errors = [];
        if ($kind === TemplateKind::Module && $selectable) {
            $errors[] = ['field' => 'selectable', 'message' => 'A module is never selectable on its own.'];
        }
        if ($kind !== TemplateKind::Ga && self::isAboutGeneralAnaesthesia($code, $titleAr, $titleEn)) {
            $errors[] = ['field' => 'kind', 'message' => 'A general anaesthesia consent must be of kind ga.'];
        }
        if ($kind !== TemplateKind::Module && self::isAboutLaOrRadiography($titleAr, $titleEn)) {
            $errors[] = ['field' => 'kind', 'message' => 'Local anaesthesia and radiography exist only as modules, never as a consent of their own.'];
        }
        if ($kind === TemplateKind::Procedure && ! $hasProcedure) {
            $errors[] = ['field' => 'procedure', 'message' => 'A procedure template needs its procedure.'];
        }
        if ($kind !== TemplateKind::Procedure && $hasProcedure) {
            $errors[] = ['field' => 'procedure', 'message' => 'Only a procedure template is linked to a procedure.'];
        }

        return $errors;
    }

    /**
     * Problems with one section's type and condition, given the template's kind.
     *
     * @return array{errors: list<string>, warnings: list<string>}
     */
    public static function section(TemplateKind $kind, SectionType $type, SectionCondition $condition, string $bodyAr, string $bodyEn): array
    {
        $errors = [];
        $warnings = [];
        $isModule = $kind === TemplateKind::Module;

        if (! $isModule && $type === SectionType::LocalAnaesthesia && $condition !== SectionCondition::LocalAnaesthesia) {
            $errors[] = 'A local_anaesthesia section outside a module needs condition local_anaesthesia.';
        }
        if (! $isModule && $type === SectionType::Radiography && $condition !== SectionCondition::Radiography) {
            $errors[] = 'A radiography section outside a module needs condition radiography.';
        }

        $text = $bodyAr."\n".$bodyEn;
        if (! $isModule && $condition === SectionCondition::Always) {
            if (preg_match('/local\s+an(a)?esthe|تخدير\s*موضعي|التخدير\s*الموضعي|البنج\s*الموضعي/iu', $text) === 1) {
                $warnings[] = 'Mentions local anaesthesia in an unconditional section; general LA text belongs in the module, procedure-specific notes in a section with condition local_anaesthesia.';
            }
            if (preg_match('/x-?ray|radiograph|\bCBCT\b|cone[\s-]beam|الأشعة|أشعة/iu', $text) === 1) {
                $warnings[] = 'Mentions radiography in an unconditional section; general imaging text belongs in the module, procedure-specific notes in a section with condition radiography.';
            }
        }
        if ($kind !== TemplateKind::Ga && preg_match('/general\s+an(a)?esthe|تخدير\s*عام|التخدير\s*العام/iu', $text) === 1) {
            $warnings[] = 'Mentions general anaesthesia: it has its own consent (kind ga) and is never merged into this one.';
        }

        return ['errors' => $errors, 'warnings' => $warnings];
    }

    /**
     * Problems with one body text. `lang` is `ar` or `en`.
     *
     * @return array{errors: list<array{line: int, message: string}>, warnings: list<array{line: int, message: string}>}
     */
    public static function body(string $text, string $lang): array
    {
        $errors = [];
        $warnings = [];
        $label = $lang === 'ar' ? 'Arabic' : 'English';

        if (trim($text) === '') {
            return ['errors' => [['line' => 0, 'message' => "The {$label} text is missing."]], 'warnings' => []];
        }
        if ($lang === 'ar' && preg_match('/\p{Arabic}/u', $text) !== 1) {
            $errors[] = ['line' => 0, 'message' => 'The Arabic text has no Arabic letters.'];
        }
        if ($lang === 'en' && preg_match('/[A-Za-z]/', $text) !== 1) {
            $errors[] = ['line' => 0, 'message' => 'The English text has no Latin letters.'];
        }

        $d = self::DIGIT;
        foreach (explode("\n", $text) as $i => $line) {
            if (preg_match("/{$d}[\\s\\x{00A0}]*[%٪]|[%٪][\\s\\x{00A0}]*{$d}/u", $line) === 1
                || preg_match("/{$d}\\s*(per\\s*cent|percent|بالمائة|بالمئة|في\\s*المائة|في\\s*المئة)/iu", $line) === 1) {
                $errors[] = ['line' => $i, 'message' => 'Percentages are not allowed: state risks qualitatively.'];
            }
            if (preg_match("/{$d}+\\s*(in|out\\s+of|of\\s+every|in\\s+every)\\s+{$d}/iu", $line) === 1
                || preg_match("/{$d}+\\s*(من\\s*كل|من\\s*أصل|في\\s*كل|لكل)\\s*{$d}/u", $line) === 1) {
                $errors[] = ['line' => $i, 'message' => 'Numeric risk rates (such as "1 in 1000") are not allowed: state risks qualitatively.'];
            } elseif (preg_match('/\b(one|a)\s+in\s+(every\s+)?(ten|hundred|a\s+hundred|thousand|a\s+thousand)\b|واحد\s+(من\s+كل|من\s+أصل|في\s+كل)/iu', $line) === 1) {
                $warnings[] = ['line' => $i, 'message' => 'Looks like a risk rate in words; state risks qualitatively.'];
            }

            $rest = preg_replace_callback('/\{\{\s*([^{}]*?)\s*\}\}/u', function (array $m) use (&$errors, $i): string {
                if (! in_array($m[1], self::PLACEHOLDERS, true)) {
                    $errors[] = ['line' => $i, 'message' => 'Unknown placeholder {{'.$m[1].'}}; known: {{'.implode('}}, {{', self::PLACEHOLDERS).'}}.'];
                }

                return '';
            }, $line) ?? $line;
            if (str_contains($rest, '{{') || str_contains($rest, '}}')) {
                $errors[] = ['line' => $i, 'message' => 'A placeholder is not closed: write {{name}}.'];
            }
            if (substr_count($line, '**') % 2 !== 0) {
                $errors[] = ['line' => $i, 'message' => 'Bold text is not closed: wrap it in a pair of ** on one line.'];
            }
            if (preg_match('/<\/?[a-z][^>]*>/i', $line) === 1) {
                $errors[] = ['line' => $i, 'message' => 'HTML is not allowed; use paragraphs, "- " bullets and **bold**.'];
            }
            if (preg_match('/^\s*(\*|•|·)\s/u', $line) === 1) {
                $warnings[] = ['line' => $i, 'message' => 'Write bullets as "- ".'];
            }
        }

        return ['errors' => $errors, 'warnings' => $warnings];
    }

    /** @return list<string> The placeholders a text uses, sorted. */
    public static function placeholdersIn(string $text): array
    {
        preg_match_all('/\{\{\s*([^{}]*?)\s*\}\}/u', $text, $m);
        $names = array_values(array_unique($m[1]));
        sort($names);

        return $names;
    }

    private static function isAboutGeneralAnaesthesia(string $code, string $titleAr, string $titleEn): bool
    {
        return preg_match('/(^|[-_.])GA($|[-_.])/i', $code) === 1
            || preg_match('/general\s+an(a)?esthe/i', $titleEn) === 1
            || preg_match('/تخدير\s*عام|التخدير\s*العام/u', $titleAr) === 1;
    }

    private static function isAboutLaOrRadiography(string $titleAr, string $titleEn): bool
    {
        return preg_match('/local\s+an(a)?esthe|radiograph|x-?ray/i', $titleEn) === 1
            || preg_match('/تخدير\s*موضعي|التخدير\s*الموضعي|الأشعة|أشعة/u', $titleAr) === 1;
    }
}
