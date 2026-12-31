<?php

declare(strict_types=1);

namespace App\Modules\Consent\Finalization;

use Carbon\CarbonImmutable;
use Illuminate\Support\Facades\View;

/**
 * The HTML of the final PDF (docs/dental-consent-api.md §12.2, plan §8.4), rendered once from the snapshot by the
 * Blade view `consent::pdf` and turned into a PDF by docgen. It is self-contained: the logo and the signature are
 * `data:` URIs and the fonts come from docgen, which fetches nothing.
 *
 * What it prints follows §9.5 for the patient (national ID in full, mobile masked with the guardian's label when it
 * is the guardian's number, age, sex, file number and department only when known, never an empty line) and §8.2 for the identity
 * record ("taken from the examination sheet / typed, reviewed by …"), and it never calls the drawn signature anything
 * more than a handwritten signature.
 */
final class ConsentPdf
{
    private const ROLE = [
        'patient' => ['المريض', 'Patient'],
        'guardian' => ['وليّ الأمر', 'Guardian'],
        'representative' => ['الممثل النظامي', 'Legal representative'],
    ];

    private const PLACEHOLDER = ['tooth' => ['السن', 'Tooth'], 'area' => ['المنطقة', 'Area']];

    /** «الجنس / Sex» as the paper form offers it, in its order. */
    private const SEX = ['male' => ['ذكر', 'Male'], 'female' => ['أنثى', 'Female']];

    /**
     * @param  string  $signaturePng  the signing party's drawing, embedded under their name
     * @param  string|null  $logoPng  the clinic's logo as it was at finalisation
     * @param  list<string>  $witnessPngs  each witness's drawing, in the order of the snapshot's witnesses
     */
    public function html(FinalSnapshot $snapshot, CarbonImmutable $finalizedAt, string $verificationCode, string $signaturePng, ?string $logoPng, array $witnessPngs = []): string
    {
        return View::make('consent::pdf', $this->data($snapshot, $finalizedAt, $verificationCode, $signaturePng, $logoPng, $witnessPngs))->render();
    }

    /**
     * @param  list<string>  $witnessPngs
     * @return array<string, mixed>
     */
    public function data(FinalSnapshot $snapshot, CarbonImmutable $finalizedAt, string $verificationCode, string $signaturePng, ?string $logoPng, array $witnessPngs = []): array
    {
        $doc = $snapshot->document;
        $header = (array) $doc['header'];
        $clinic = (array) $header['clinic'];
        $patient = (array) $header['patient'];
        $tz = $snapshot->clinic['timezone'];
        $party = $snapshot->signatory;
        $parent = isset($header['parent']) ? (array) $header['parent'] : null;

        return [
            'number' => (string) $doc['number'],
            'layout' => (string) $doc['layout'],
            'watermark' => $doc['watermark'] !== null,
            'title_ar' => (string) $header['title_ar'],
            'title_en' => (string) $header['title_en'],
            'clinic_ar' => (string) $clinic['name_ar'],
            'clinic_en' => $clinic['name_en'] === null ? null : (string) $clinic['name_en'],
            'clinic_city' => self::optional($clinic['city'] ?? null),
            'clinic_licence' => self::optional($clinic['licence_no'] ?? null),
            'logo' => $logoPng === null ? null : [
                'src' => 'data:image/png;base64,'.base64_encode($logoPng),
                'height_mm' => (int) (((array) ($clinic['logo'] ?? []))['height_mm'] ?? $snapshot->clinic['logo_max_height_mm']),
            ],
            'patient_rows' => $this->patientRows($patient, $header['department'] ?? null),
            'doctor_rows' => array_values(array_filter([
                ['الطبيب', 'Doctor', (string) ((array) $header['doctor'])['name']],
                ((array) $header['doctor'])['licence_no'] === null ? null : ['رقم الترخيص المهني', 'Licence no.', (string) ((array) $header['doctor'])['licence_no']],
                ['تاريخ الإقرار', 'Date', (string) $header['date']],
            ])),
            'parent' => $parent === null ? null : [
                'number' => (string) ($parent['number'] ?? ''),
                'signed_at' => isset($parent['signed_at']) && is_string($parent['signed_at']) ? self::time($parent['signed_at'], $tz) : null,
            ],
            'identity' => $this->identity($snapshot->identity, $tz),
            'procedures' => array_map(fn (mixed $p): array => [
                'name_ar' => (string) ((array) $p)['name_ar'],
                'name_en' => (string) ((array) $p)['name_en'],
                'details' => $this->placeholders((array) (((array) $p)['placeholders'] ?? [])),
                'fields' => $this->fields((array) (((array) $p)['fields'] ?? [])),
            ], (array) $header['procedures']),
            // A general consent's own template fields (older documents and other kinds have none).
            'fields' => $this->fields((array) ($header['fields'] ?? [])),
            'teeth' => $this->teeth((array) $header['procedures']),
            'blocks' => array_map(fn (mixed $b): array => [
                'key' => (string) ((array) $b)['key'],
                'ar' => PdfMarkup::html(((array) $b)['body_ar'] ?? null),
                'en' => PdfMarkup::html(((array) $b)['body_en'] ?? null),
            ], (array) $doc['blocks']),
            'signatory' => [
                'role_ar' => self::ROLE[$party['role']][0] ?? $party['role'],
                'role_en' => self::ROLE[$party['role']][1] ?? $party['role'],
                'name' => $party['full_name'],
                'relation' => $party['relation'],
                'id_last4' => $party['id_last4'],
                'signature' => 'data:image/png;base64,'.base64_encode($signaturePng),
                'confirmed_at' => self::time($party['confirmed_at'], $tz),
                'revision_no' => $party['revision_no'],
            ],
            // §11.1: the optional witnesses, in the order they were added, each with their drawing.
            'witnesses' => array_map(fn (array $w, int $i): array => [
                'name' => $w['full_name'],
                'signature' => isset($witnessPngs[$i]) ? 'data:image/png;base64,'.base64_encode($witnessPngs[$i]) : null,
                'signed_at' => self::time($w['signed_at'], $tz),
            ], $snapshot->witnesses, array_keys($snapshot->witnesses)),
            'doctor_ack' => [
                'name' => $snapshot->doctor['name'],
                'licence_no' => $snapshot->doctor['licence_no'],
                'finalized_at' => self::time($finalizedAt->toIso8601ZuluString(), $tz),
            ],
            'footer' => [
                'left' => self::cssString($doc['number'].' · '.$snapshot->versionLabels()),
                'right' => self::cssString($verificationCode),
            ],
            'verification_code' => $verificationCode,
            'timezone' => $tz,
        ];
    }

    /** "2026-12-19 17:05 (Asia/Riyadh)": the clinic's local time, Latin digits. */
    public static function time(string $utc, string $timezone): string
    {
        return CarbonImmutable::parse($utc)->setTimezone($timezone)->format('Y-m-d H:i')." ({$timezone})";
    }

    /**
     * §9.5: name, national ID (in full), mobile (masked; the guardian's label when it is theirs), then age, sex, file
     * number and department only when present. A missing optional value leaves no row at all. The sex is drawn as on
     * the paper form: both options, the chosen one ticked (the fourth item; the third is then its plain text).
     *
     * @param  array<string, mixed>  $p
     * @return list<array{0: string, 1: string, 2: string, 3?: list<array{0: string, 1: string, 2: bool}>}>
     */
    private function patientRows(array $p, mixed $department): array
    {
        $guardianMobile = ($p['mobile_owner'] ?? 'patient') === 'guardian';
        $sex = $p['sex'] ?? null;
        $sex = isset(self::SEX[$sex]) ? $sex : null;
        $rows = [
            ['اسم المريض', 'Patient name', $p['full_name'] ?? null],
            ['رقم الهوية', 'National ID', $p['national_id'] ?? null],
            [$guardianMobile ? 'جوال وليّ الأمر' : 'الجوال', $guardianMobile ? "Guardian's mobile" : 'Mobile', $p['mobile_masked'] ?? null],
            ['العمر', 'Age', isset($p['age']) ? (string) $p['age'] : null],
            $sex === null ? null : ['الجنس', 'Sex', implode(' / ', self::SEX[$sex]), array_map(
                fn (string $key): array => [self::SEX[$key][0], self::SEX[$key][1], $key === $sex],
                array_keys(self::SEX),
            )],
            ['رقم الملف الطبي', 'Medical file no.', $p['medical_file_no'] ?? null],
            ['القسم / الوحدة', 'Dept.', self::optional($department)],
        ];

        return array_values(array_map(
            fn (array $r): array => [$r[0], $r[1], (string) $r[2], ...isset($r[3]) ? [3 => $r[3]] : []],
            array_filter($rows, fn (?array $r): bool => $r !== null && is_string($r[2]) && trim($r[2]) !== ''),
        ));
    }

    /**
     * The teeth marked for the procedures, for the tooth charts: FDI numbers read from each procedure's tooth blank,
     * split into the permanent (11–48) and primary (51–85) dentitions, plus the list as written on the form.
     *
     * @param  array<int|string, mixed>  $procedures
     * @return array{permanent: list<int>, primary: list<int>, list: string}|null null when no tooth is marked
     */
    private function teeth(array $procedures): ?array
    {
        $marked = [];
        foreach ($procedures as $p) {
            $tooth = ((array) (((array) $p)['placeholders'] ?? []))['tooth'] ?? null;
            if (is_string($tooth) && preg_match_all('/(?<!\d)([1-4][1-8]|[5-8][1-5])(?!\d)/', $tooth, $m) > 0) {
                foreach ($m[1] as $n) {
                    $marked[(int) $n] = true;
                }
            }
        }
        if ($marked === []) {
            return null;
        }
        $numbers = array_keys($marked);
        usort($numbers, fn (int $a, int $b): int => [intdiv($a, 10), $a % 10] <=> [intdiv($b, 10), $b % 10]);

        return [
            'permanent' => array_values(array_filter($numbers, fn (int $n): bool => $n < 50)),
            'primary' => array_values(array_filter($numbers, fn (int $n): bool => $n > 50)),
            'list' => implode(', ', $numbers),
        ];
    }

    private static function optional(mixed $value): ?string
    {
        return is_string($value) && trim($value) !== '' ? trim($value) : null;
    }

    /**
     * @param  array<string, mixed>  $placeholders
     * @return list<array{0: string, 1: string, 2: string}>
     */
    private function placeholders(array $placeholders): array
    {
        $out = [];
        foreach (self::PLACEHOLDER as $key => [$ar, $en]) {
            if (isset($placeholders[$key]) && is_string($placeholders[$key]) && $placeholders[$key] !== '') {
                $out[] = [$ar, $en, $placeholders[$key]];
            }
        }

        return $out;
    }

    /**
     * The template fields under a procedure, as the header froze them (documents signed before fields existed have
     * none): each with its labels, every option with whether it is ticked, the Other text and the text value.
     *
     * @param  array<int|string, mixed>  $fields
     * @return list<array{type: string, label_ar: string, label_en: string, options: list<array{0: string, 1: string, 2: bool}>, other: string|null, text: string|null}>
     */
    private function fields(array $fields): array
    {
        $out = [];
        foreach ($fields as $f) {
            $f = (array) $f;
            $out[] = [
                'type' => (string) ($f['type'] ?? 'text'),
                'label_ar' => (string) ($f['label_ar'] ?? ''),
                'label_en' => (string) ($f['label_en'] ?? ''),
                'options' => array_values(array_map(fn (mixed $o): array => [
                    (string) (((array) $o)['label_ar'] ?? ''), (string) (((array) $o)['label_en'] ?? ''), (((array) $o)['checked'] ?? false) === true,
                ], (array) ($f['options'] ?? []))),
                'other' => self::optional($f['other'] ?? null),
                'text' => self::optional($f['text'] ?? null),
            ];
        }

        return $out;
    }

    /**
     * Plan §8.2: where the patient's details came from and who reviewed them, and nothing stronger.
     *
     * @param  array<string, mixed>  $identity
     * @return list<array{0: string, 1: string, 2: string}>
     */
    private function identity(array $identity, string $tz): array
    {
        $rows = [];
        $by = $identity['confirmed_by']['name'] ?? null;
        if (is_string($by) && is_string($identity['confirmed_at'] ?? null)) {
            $rows[] = ['مصدر بيانات المريض', 'Source of patient details', $identity['source'] === 'ocr' ? 'ورقة الفحص · Examination sheet' : 'إدخال يدوي · Typed in'];
            $rows[] = ['راجع البيانات وأكّدها', 'Reviewed and confirmed by', $by];
            $rows[] = ['وقت المراجعة', 'Reviewed at', self::time($identity['confirmed_at'], $tz)];
        }
        $checkedBy = $identity['document_checked_by']['name'] ?? null;
        if (is_string($checkedBy) && is_string($identity['document_checked_at'] ?? null)) {
            $rows[] = ['اطّلع على وثيقة هوية المريض', "Checked the patient's ID document", $checkedBy];
            $rows[] = ['وقت الاطّلاع على الوثيقة', 'ID document checked at', self::time($identity['document_checked_at'], $tz)];
        }

        return $rows;
    }

    /** A CSS string literal for the page-margin boxes. */
    private static function cssString(string $text): string
    {
        return '"'.str_replace(['\\', '"', "\n", '<', '>'], ['\\\\', '\\"', ' ', '\\3C ', '\\3E '], $text).'"';
    }
}
