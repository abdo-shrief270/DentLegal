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
    /** Typed by the doctor for each procedure in the wizard. */
    public const PROCEDURE_PLACEHOLDERS = ['tooth', 'area'];

    /** Filled from the patient record when the document is shown (docs/dental-consent-api.md §9.5). */
    public const PATIENT_PLACEHOLDERS = ['patient_name', 'patient_national_id', 'patient_mobile', 'patient_age', 'medical_record_number'];

    /** Every placeholder a template may use. */
    public const PLACEHOLDERS = [...self::PROCEDURE_PLACEHOLDERS, ...self::PATIENT_PLACEHOLDERS];

    private const DIGIT = '[0-9\x{0660}-\x{0669}\x{06F0}-\x{06F9}]';

    /**
     * Problems with the template as a whole (its kind, code and titles).
     *
     * @return list<array{field: string, code: string, message: string}>
     */
    public static function template(TemplateKind $kind, string $code, string $titleAr, string $titleEn, bool $selectable, bool $hasProcedure): array
    {
        $errors = [];
        if ($kind === TemplateKind::Module && $selectable) {
            $errors[] = ['field' => 'selectable', 'code' => 'module_not_selectable', 'message' => 'لا يمكن اختيار الوحدة منفردة.'];
        } elseif ($kind->neverSelectable() && $selectable) {
            // §12.3: the server picks the withdrawal or addendum template; the doctor never chooses one.
            $errors[] = ['field' => 'selectable', 'code' => 'kind_not_selectable', 'message' => 'نموذج سحب الموافقة أو الملحق لا يُختار من المكتبة، بل يستخدمه النظام تلقائيًا.'];
        }
        if ($kind !== TemplateKind::Ga && self::isAboutGeneralAnaesthesia($code, $titleAr, $titleEn)) {
            $errors[] = ['field' => 'kind', 'code' => 'ga_kind_required', 'message' => 'إقرار التخدير العام يجب أن يكون من النوع ga.'];
        }
        if ($kind !== TemplateKind::Module && self::isAboutLaOrRadiography($titleAr, $titleEn)) {
            $errors[] = ['field' => 'kind', 'code' => 'module_only_content', 'message' => 'التخدير الموضعي والأشعة وحدات فقط، ولا يكون لأي منهما إقرار مستقل.'];
        }
        if ($kind === TemplateKind::Procedure && ! $hasProcedure) {
            $errors[] = ['field' => 'procedure', 'code' => 'procedure_required', 'message' => 'نموذج الإجراء يحتاج إلى تحديد إجرائه.'];
        }
        if ($kind !== TemplateKind::Procedure && $hasProcedure) {
            $errors[] = ['field' => 'procedure', 'code' => 'procedure_not_allowed', 'message' => 'لا يُربط بإجراء إلا نموذج من النوع procedure.'];
        }

        return $errors;
    }

    /**
     * Problems with one section's type and condition, given the template's kind.
     *
     * @return array{errors: list<array{code: string, message: string}>, warnings: list<string>}
     */
    public static function section(TemplateKind $kind, SectionType $type, SectionCondition $condition, string $bodyAr, string $bodyEn): array
    {
        $errors = [];
        $warnings = [];
        $isModule = $kind === TemplateKind::Module;

        if (! $isModule && $type === SectionType::LocalAnaesthesia && $condition !== SectionCondition::LocalAnaesthesia) {
            $errors[] = ['code' => 'condition_required', 'message' => 'قسم local_anaesthesia خارج الوحدة يحتاج الشرط local_anaesthesia.'];
        }
        if (! $isModule && $type === SectionType::Radiography && $condition !== SectionCondition::Radiography) {
            $errors[] = ['code' => 'condition_required', 'message' => 'قسم radiography خارج الوحدة يحتاج الشرط radiography.'];
        }

        $text = $bodyAr."\n".$bodyEn;
        if (! $isModule && $condition === SectionCondition::Always) {
            if (preg_match('/local\s+an(a)?esthe|تخدير\s*موضعي|التخدير\s*الموضعي|البنج\s*الموضعي/iu', $text) === 1) {
                $warnings[] = 'النص يذكر التخدير الموضعي في قسم بلا شرط؛ النص العام للتخدير مكانه الوحدة، والملاحظات الخاصة بالإجراء توضع في قسم بالشرط local_anaesthesia.';
            }
            if (preg_match('/x-?ray|radiograph|\bCBCT\b|cone[\s-]beam|الأشعة|أشعة/iu', $text) === 1) {
                $warnings[] = 'النص يذكر الأشعة في قسم بلا شرط؛ النص العام للتصوير مكانه الوحدة، والملاحظات الخاصة بالإجراء توضع في قسم بالشرط radiography.';
            }
        }
        if ($kind !== TemplateKind::Ga && preg_match('/general\s+an(a)?esthe|تخدير\s*عام|التخدير\s*العام/iu', $text) === 1) {
            $warnings[] = 'النص يذكر التخدير العام، وله إقرار مستقل (النوع ga) ولا يُدمج في هذا الإقرار.';
        }

        return ['errors' => $errors, 'warnings' => $warnings];
    }

    /**
     * Problems with one body text. `lang` is `ar` or `en`.
     *
     * @return array{errors: list<array{line: int, code: string, message: string}>, warnings: list<array{line: int, message: string}>}
     */
    public static function body(string $text, string $lang): array
    {
        $errors = [];
        $warnings = [];
        $label = $lang === 'ar' ? 'العربي' : 'الإنجليزي';

        if (trim($text) === '') {
            return ['errors' => [['line' => 0, 'code' => 'text_missing', 'message' => "النص {$label} مفقود."]], 'warnings' => []];
        }
        if ($lang === 'ar' && preg_match('/\p{Arabic}/u', $text) !== 1) {
            $errors[] = ['line' => 0, 'code' => 'no_arabic_letters', 'message' => 'النص العربي لا يحتوي على حروف عربية.'];
        }
        if ($lang === 'en' && preg_match('/[A-Za-z]/', $text) !== 1) {
            $errors[] = ['line' => 0, 'code' => 'no_latin_letters', 'message' => 'النص الإنجليزي لا يحتوي على حروف لاتينية.'];
        }

        foreach (explode("\n", $text) as $i => $line) {
            $rates = self::rateErrors($line);
            foreach ($rates as $e) {
                $errors[] = ['line' => $i, ...$e];
            }
            if (! in_array('risk_rate_not_allowed', array_column($rates, 'code'), true) && preg_match('/\b(one|a)\s+in\s+(every\s+)?(ten|hundred|a\s+hundred|thousand|a\s+thousand)\b|واحد\s+(من\s+كل|من\s+أصل|في\s+كل)/iu', $line) === 1) {
                $warnings[] = ['line' => $i, 'message' => 'يبدو أن النص يتضمن معدلَ خطر مكتوبًا بالكلمات؛ صِف المخاطر وصفًا نوعيًا.'];
            }

            $rest = preg_replace_callback('/\{\{\s*([^{}]*?)\s*\}\}/u', function (array $m) use (&$errors, $i): string {
                if (! in_array($m[1], self::PLACEHOLDERS, true)) {
                    $errors[] = ['line' => $i, 'code' => 'unknown_placeholder', 'message' => 'حقل غير معروف {{'.$m[1].'}}؛ الحقول المعروفة: {{'.implode('}}، {{', self::PLACEHOLDERS).'}}.'];
                }

                return '';
            }, $line) ?? $line;
            if (str_contains($rest, '{{') || str_contains($rest, '}}')) {
                $errors[] = ['line' => $i, 'code' => 'unclosed_placeholder', 'message' => 'حقل غير مغلق: اكتبه هكذا {{name}}.'];
            }
            foreach (self::markupErrors($line) as $e) {
                $errors[] = ['line' => $i, ...$e];
            }
            if (preg_match('/^\s*(\*|•|·)\s/u', $line) === 1) {
                $warnings[] = ['line' => $i, 'message' => 'اكتب النقاط بالصيغة «- ».'];
            }
        }

        return ['errors' => $errors, 'warnings' => $warnings];
    }

    /**
     * Problems with one label of a template field (docs/dental-consent-template-format.md, `@field`): a single line of
     * plain text, up to [max] characters, with Arabic letters (`ar`) or Latin letters (`en`), no markup, no `|` (the
     * option separator) and, as everywhere, no percentages or numeric risk rates.
     *
     * @return list<array{code: string, message: string}>
     */
    public static function label(string $text, string $lang, int $max): array
    {
        $label = $lang === 'ar' ? 'العربي' : 'الإنجليزي';
        if (trim($text) === '') {
            return [['code' => 'label_missing', 'message' => "العنوان {$label} مفقود."]];
        }
        $errors = [];
        if (mb_strlen($text) > $max) {
            $errors[] = ['code' => 'label_too_long', 'message' => "العنوان {$label} أطول من {$max} حرفًا."];
        }
        if ($lang === 'ar' && preg_match('/\p{Arabic}/u', $text) !== 1) {
            $errors[] = ['code' => 'no_arabic_letters', 'message' => 'العنوان العربي لا يحتوي على حروف عربية.'];
        }
        if ($lang === 'en' && preg_match('/[A-Za-z]/', $text) !== 1) {
            $errors[] = ['code' => 'no_latin_letters', 'message' => 'العنوان الإنجليزي لا يحتوي على حروف لاتينية.'];
        }
        if (preg_match('/[<>|]|\{\{|\}\}|\*\*/u', $text) === 1) {
            $errors[] = ['code' => 'label_markup', 'message' => 'العنوان نص عادي: بلا وسوم ولا ** ولا {{…}} ولا «|».'];
        }

        return [...$errors, ...self::rateErrors($text)];
    }

    /**
     * Percentages and numeric risk rates on one line (plan §6.6).
     *
     * @return list<array{code: string, message: string}>
     */
    private static function rateErrors(string $line): array
    {
        $d = self::DIGIT;
        $errors = [];
        if (preg_match("/{$d}[\\s\\x{00A0}]*[%٪]|[%٪][\\s\\x{00A0}]*{$d}/u", $line) === 1
            || preg_match("/{$d}\\s*(per\\s*cent|percent|بالمائة|بالمئة|في\\s*المائة|في\\s*المئة)/iu", $line) === 1) {
            $errors[] = ['code' => 'percentage_not_allowed', 'message' => 'النسب المئوية غير مسموحة: صِف المخاطر وصفًا نوعيًا.'];
        }
        if (preg_match("/{$d}+\\s*(in|out\\s+of|of\\s+every|in\\s+every)\\s+{$d}/iu", $line) === 1
            || preg_match("/{$d}+\\s*(من\\s*كل|من\\s*أصل|في\\s*كل|لكل)\\s*{$d}/u", $line) === 1) {
            $errors[] = ['code' => 'risk_rate_not_allowed', 'message' => 'معدلات المخاطر الرقمية (مثل «1 من كل 1000») غير مسموحة: صِف المخاطر وصفًا نوعيًا.'];
        }

        return $errors;
    }

    /**
     * The doctor's own text in a consent (docs/dental-consent-api.md §10): the same safe subset as a template body
     * (paragraphs, «- » bullets, **bold**, no HTML), without the library's clinical checks (no percentage or risk-rate
     * check) and without placeholders, which nothing would fill.
     *
     * @return list<array{code: string, message: string}> One entry per problem, in line order, each code once.
     */
    public static function freeText(string $text): array
    {
        $errors = [];
        foreach (explode("\n", $text) as $line) {
            foreach (self::markupErrors($line) as $e) {
                $errors[$e['code']] ??= $e;
            }
            if (str_contains($line, '{{') || str_contains($line, '}}')) {
                $errors['placeholder_not_allowed'] ??= ['code' => 'placeholder_not_allowed', 'message' => 'لا تُكتب الحقول {{…}} في النص المضاف؛ اكتب القيمة نفسها.'];
            }
        }

        return array_values($errors);
    }

    /**
     * Unclosed bold and HTML on one line: shared by template bodies and the doctor's own text.
     *
     * @return list<array{code: string, message: string}>
     */
    private static function markupErrors(string $line): array
    {
        $errors = [];
        if (substr_count($line, '**') % 2 !== 0) {
            $errors[] = ['code' => 'unclosed_bold', 'message' => 'النص الغامق غير مغلق: ضعه بين زوج من ** في السطر نفسه.'];
        }
        if (preg_match('/<\/?[a-z][^>]*>/i', $line) === 1) {
            $errors[] = ['code' => 'html_not_allowed', 'message' => 'وسوم HTML غير مسموحة؛ استخدم الفقرات والنقاط «- » و**الغامق**.'];
        }

        return $errors;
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
