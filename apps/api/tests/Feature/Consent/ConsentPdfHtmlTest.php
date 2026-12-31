<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Finalization\ConsentPdf;
use App\Modules\Consent\Finalization\FinalSnapshot;
use App\Modules\Consent\Finalization\PdfMarkup;
use App\Modules\Consent\Finalization\ToothGlyph;
use Carbon\CarbonImmutable;
use Tests\TestCase;

/** docs/dental-consent-api.md §12.2: the HTML the final PDF is rendered from (Blade view `consent::pdf`). Synthetic. */
class ConsentPdfHtmlTest extends TestCase
{
    public const SIGNATURE_PNG = "\x89PNG\r\n\x1a\nsynthetic-signature";

    /**
     * @param  array<string, mixed>  $patient
     * @param  array<string, mixed>  $signatory
     * @param  array<string, mixed>  $header  keys added to (or replacing) the header's
     */
    public static function snapshot(array $patient = [], array $signatory = [], string $layout = 'side_by_side', ?array $blocks = null, array $header = []): FinalSnapshot
    {
        $blocks ??= [
            ['key' => 'p1.s1', 'body_ar' => "سيُجرى **علاج عصب** للسن 36.\n- قد يحدث ألم خفيف\n- قد يلزم أكثر من زيارة", 'body_en' => "A **root canal treatment** on tooth 36.\n- Mild pain may occur\n- More than one visit may be needed"],
            ['key' => 'g.s1', 'body_ar' => 'قرأت النص وفهمته <script>alert(1)</script>', 'body_en' => 'I have read and understood this text.'],
        ];

        return new FinalSnapshot(
            document: [
                'consent_id' => '00000000-0000-7000-8000-000000000001', 'number' => 'DC-2026-000123', 'revision_no' => 2, 'layout' => $layout,
                'watermark' => null,
                'header' => [
                    'clinic' => ['name_ar' => 'عيادة الابتسامة التجريبية', 'name_en' => 'Synthetic Smile Clinic', 'logo' => null],
                    'doctor' => ['name' => 'د. سارة التجريبية', 'licence_no' => 'TEST-LIC-0042'],
                    'patient' => [
                        'full_name' => 'خالد مريض تجريبي', 'national_id' => '1000000017', 'medical_file_no' => 'F-7781',
                        'mobile_masked' => '05• ••• 0101', 'mobile_owner' => 'patient', 'age' => 34, ...$patient,
                    ],
                    'date' => '2026-12-19', 'title_ar' => 'إقرار موافقة مستنيرة', 'title_en' => 'Informed consent',
                    'procedures' => [['name_ar' => 'علاج عصب', 'name_en' => 'Root canal treatment', 'placeholders' => ['tooth' => '36']]],
                    ...$header,
                ],
                'blocks' => array_map(fn (array $b): array => [
                    'key' => $b['key'], 'group' => 'procedure', 'procedure_index' => 1, 'section_type' => 'description', 'condition' => 'always',
                    'dedupe_key' => null, 'edit_policy' => 'locked', 'mandatory' => true, 'review_on_change' => false,
                    'body_ar' => $b['body_ar'], 'body_en' => $b['body_en'],
                    'source' => ['template_id' => null, 'version_id' => null, 'section_id' => null],
                ], $blocks),
            ],
            documentSha256: str_repeat('a', 64),
            signatory: [
                'role' => 'patient', 'full_name' => 'خالد مريض تجريبي', 'relation' => null, 'id_last4' => null,
                'review_completed_at' => '2026-12-19T10:00:00Z', 'signature_captured_at' => '2026-12-19T10:02:00Z',
                'confirmed_at' => '2026-12-19T10:03:00Z', 'revision_no' => 2, 'signature_sha256' => str_repeat('b', 64),
                'signature_file_id' => '00000000-0000-7000-8000-000000000002', ...$signatory,
            ],
            doctor: ['id' => '00000000-0000-7000-8000-000000000003', 'name' => 'د. سارة التجريبية', 'licence_no' => 'TEST-LIC-0042'],
            clinic: ['id' => '00000000-0000-7000-8000-000000000004', 'name_ar' => 'عيادة الابتسامة التجريبية', 'name_en' => 'Synthetic Smile Clinic',
                'timezone' => 'Asia/Riyadh', 'logo_max_height_mm' => 18, 'logo_id' => null],
            identity: ['source' => 'ocr', 'confirmed_by' => ['id' => 'x', 'name' => 'موظف استقبال تجريبي'], 'confirmed_at' => '2026-12-19T09:50:00Z',
                'document_checked_by' => null, 'document_checked_at' => null],
            templateVersions: [
                ['template_id' => 't1', 'code' => 'ENDO-RCT', 'version_id' => 'v1', 'version_no' => 2, 'status' => 'published'],
                ['template_id' => 't2', 'code' => 'MOD-LA-GENERAL', 'version_id' => 'v2', 'version_no' => 1, 'status' => 'published'],
            ],
            logo: null,
        );
    }

    private function html(FinalSnapshot $snapshot): string
    {
        return app(ConsentPdf::class)->html($snapshot, CarbonImmutable::parse('2026-12-19T10:10:00Z'), 'DCV-7K2M9QXH4T', self::SIGNATURE_PNG, null);
    }

    /** The text of the table rows of one section of the page, in order. */
    private function rows(string $html, string $tableId): array
    {
        $doc = new \DOMDocument;
        @$doc->loadHTML('<?xml encoding="utf-8"?>'.$html);
        $table = $doc->getElementById($tableId);
        $this->assertNotNull($table, "#{$tableId} is on the page");
        $rows = [];
        foreach ($table->getElementsByTagName('tr') as $tr) {
            $rows[] = self::rowText($tr);
        }

        return $rows;
    }

    /** A table row's cells, each with its whitespace collapsed, joined by one space. */
    private static function rowText(\DOMElement $tr): string
    {
        $cells = [];
        foreach ($tr->getElementsByTagName('td') as $td) {
            $cells[] = trim((string) preg_replace('/\s+/u', ' ', $td->textContent));
        }

        return implode(' ', $cells);
    }

    public function test_the_patient_block_follows_the_document_rules(): void
    {
        // Two facts per row, as on the client's forms; the teeth marked for the procedures close the table.
        $rows = $this->rows($this->html(self::snapshot()), 'patient');
        $this->assertSame([
            'اسم المريض Patient name خالد مريض تجريبي رقم الهوية National ID 1000000017',
            'الجوال Mobile 05• ••• 0101 العمر Age 34',
            'رقم الملف الطبي Medical file no. F-7781 رقم السن Tooth No. 36',
        ], $rows);

        // No age, no file number, the guardian's mobile: no empty facts, and the guardian's label.
        $rows = $this->rows($this->html(self::snapshot(['age' => null, 'medical_file_no' => null, 'mobile_owner' => 'guardian'])), 'patient');
        $this->assertSame([
            'اسم المريض Patient name خالد مريض تجريبي رقم الهوية National ID 1000000017',
            "جوال وليّ الأمر Guardian's mobile 05• ••• 0101 رقم السن Tooth No. 36",
        ], $rows);
        $html = $this->html(self::snapshot(['age' => null, 'medical_file_no' => null]));
        $this->assertStringNotContainsString('Age', $html);
        $this->assertStringNotContainsString('{{', $html);
    }

    public function test_sex_and_department_appear_as_on_the_paper_form_only_when_set(): void
    {
        // «الجنس / Sex» with both options and the chosen one ticked; the department as a plain fact.
        $html = $this->html(self::snapshot(['sex' => 'female'], header: ['department' => 'قسم التقويم Ortho']));
        $this->assertSame([
            'اسم المريض Patient name خالد مريض تجريبي رقم الهوية National ID 1000000017',
            'الجوال Mobile 05• ••• 0101 العمر Age 34',
            'الجنس Sex ذكر / Male أنثى / Female رقم الملف الطبي Medical file no. F-7781',
            'القسم / الوحدة Dept. قسم التقويم Ortho رقم السن Tooth No. 36',
        ], $this->rows($html, 'patient'));
        $this->assertStringContainsString('<span class="opt"><span class="cb"></span>ذكر / Male</span> <span class="opt"><span class="cb on"></span>أنثى / Female</span>', $html);

        $html = $this->html(self::snapshot(['sex' => 'male']));
        $this->assertStringContainsString('<span class="opt"><span class="cb on"></span>ذكر / Male</span> <span class="opt"><span class="cb"></span>أنثى / Female</span>', $html);
        $this->assertStringNotContainsString('Dept.', $html);

        // Not set (null, blank, an unknown value), or a document from before the fields existed: no row at all.
        foreach ([self::snapshot(['sex' => null], header: ['department' => null]), self::snapshot(['sex' => 'x'], header: ['department' => '  ']), self::snapshot()] as $snapshot) {
            $html = $this->html($snapshot);
            $this->assertStringNotContainsString('Sex', $html);
            $this->assertStringNotContainsString('Dept.', $html);
            $this->assertCount(3, $this->rows($html, 'patient'));
        }
    }

    public function test_the_signature_is_directly_under_the_signatorys_name_with_the_confirmation(): void
    {
        $html = $this->html(self::snapshot(signatory: ['role' => 'guardian', 'full_name' => 'وليّ أمر تجريبي', 'relation' => 'الأب', 'id_last4' => '0025']));
        $doc = new \DOMDocument;
        @$doc->loadHTML('<?xml encoding="utf-8"?>'.$html);
        $signing = $doc->getElementById('signing');
        $children = [];
        foreach ($signing->childNodes as $node) {
            if ($node instanceof \DOMElement) {
                $children[] = $node;
            }
        }
        $this->assertSame('وليّ الأمر / Guardian', trim($children[0]->textContent));
        // «أنا الموقع أدناه»: the guardian's box is the ticked one.
        $this->assertStringContainsString('<span class="cb on"></span>ولي الأمر', $html);
        $this->assertStringContainsString('<span class="cb"></span>المريض', $html);
        $this->assertSame('وليّ أمر تجريبي', trim($children[1]->textContent));
        $img = $children[2]->getElementsByTagName('img')->item(0);
        $this->assertSame('data:image/png;base64,'.base64_encode(self::SIGNATURE_PNG), $img?->getAttribute('src'), 'The next thing after the name is the signature.');
        $this->assertSame([
            'صلة الموقّع بالمريض / Relation الأب',
            'آخر 4 أرقام من الهوية / ID last 4 0025',
            'وقت التأكيد / Confirmed at 2026-12-19 13:03 (Asia/Riyadh)',
            'رقم النسخة / Revision no. 2',
        ], array_map(self::rowText(...), iterator_to_array($children[3]->getElementsByTagName('tr'))));
        // The doctor's acknowledgement with the finalisation time in the clinic's zone.
        $this->assertContains('وقت الاعتماد / Finalised at 2026-12-19 13:10 (Asia/Riyadh)', $this->rows($html, 'doctor-ack-facts'));
    }

    public function test_witnesses_are_a_table_after_the_signatures_only_when_there_are_any(): void
    {
        // None: the page as before.
        $html = $this->html(self::snapshot());
        $this->assertStringNotContainsString('id="witnesses"', $html);
        $this->assertStringContainsString('<td>Signatures &amp; Confirmation &nbsp;|&nbsp; التواقيع والاعتماد</td>', $html);
        $this->assertStringNotContainsString('Witness', $html);

        $s = self::snapshot();
        $witnesses = [
            ['full_name' => 'شاهد تجريبي أول', 'signature_file_id' => 'w1', 'signature_sha256' => str_repeat('c', 64), 'signed_at' => '2026-12-19T10:05:00Z'],
            ['full_name' => 'Synthetic <b>Witness</b>', 'signature_file_id' => 'w2', 'signature_sha256' => str_repeat('d', 64), 'signed_at' => '2026-12-19T10:06:00Z'],
        ];
        $snapshot = new FinalSnapshot($s->document, $s->documentSha256, $s->signatory, $s->doctor, $s->clinic, $s->identity, $s->templateVersions, $s->logo, $witnesses);
        $pngs = ["\x89PNG\r\n\x1a\nwitness-one", "\x89PNG\r\n\x1a\nwitness-two"];
        $html = app(ConsentPdf::class)->html($snapshot, CarbonImmutable::parse('2026-12-19T10:10:00Z'), 'DCV-7K2M9QXH4T', self::SIGNATURE_PNG, null, $pngs);

        $this->assertStringContainsString('<td>Signatures, Confirmation &amp; Witnesses &nbsp;|&nbsp; التواقيع والاعتماد والشهود</td>', $html);
        $this->assertStringNotContainsString('<td>Signatures &amp; Confirmation', $html);
        $this->assertStringContainsString('<table class="witnesses" dir="ltr" id="witnesses">', $html);
        $this->assertLessThan(strpos($html, 'id="witnesses"'), strpos($html, 'id="doctor-ack-facts"'), 'After the signatures table.');
        // Header, then one row per witness in order, the times in the clinic's zone; names escaped.
        $this->assertSame([
            '# Witness Name / الاسم Signature / التوقيع Date/Time / التاريخ والوقت',
            '1 شاهد تجريبي أول  2026-12-19 13:05 (Asia/Riyadh)',
            '2 Synthetic <b>Witness</b>  2026-12-19 13:06 (Asia/Riyadh)',
        ], $this->rows($html, 'witnesses'));
        $this->assertStringContainsString('Synthetic &lt;b&gt;Witness&lt;/b&gt;', $html);
        $this->assertLessThan(
            strpos($html, 'data:image/png;base64,'.base64_encode($pngs[1])),
            strpos($html, 'data:image/png;base64,'.base64_encode($pngs[0])),
        );
        foreach (['fingerprint', 'بصمة', 'digital signature', 'توقيع رقمي', 'توقيع إلكتروني', 'electronic signature', 'verified identity', 'biometric'] as $word) {
            $this->assertStringNotContainsStringIgnoringCase($word, $html);
        }
    }

    public function test_footer_body_and_wording(): void
    {
        $html = $this->html(self::snapshot());
        // Footer on every page: number, template versions, page x of y, verification code.
        $this->assertStringContainsString('@bottom-left { content: "DC-2026-000123 · ENDO-RCT v2, MOD-LA-GENERAL v1"', $html);
        $this->assertStringContainsString('@bottom-right { content: "DCV-7K2M9QXH4T"', $html);
        $this->assertStringContainsString('"Page " counter(page) " of " counter(pages)', $html);
        $this->assertStringContainsString('"  ·  صفحة " counter(page) " من " counter(pages)', $html);
        $this->assertStringContainsString('size: A4', $html);
        $this->assertStringContainsString('margin: 15mm', $html);
        // Markup: bold and bullets only, everything else escaped.
        $this->assertStringContainsString('سيُجرى <strong>علاج عصب</strong> للسن 36.', $html);
        $this->assertStringContainsString('<ul><li>Mild pain may occur</li><li>More than one visit may be needed</li></ul>', $html);
        $this->assertStringNotContainsString('<script>', $html);
        $this->assertStringContainsString('&lt;script&gt;', $html);
        // Side by side: Arabic in the right column, English in the left, per block.
        $this->assertMatchesRegularExpression('#<table class="block" dir="ltr" data-key="p1.s1"><tr>\s*<td class="en" lang="en">.*?</td>\s*<td class="ar" lang="ar">#su', $html);
        // No logo: the clinic's name as the heading.
        $this->assertStringContainsString('<div class="name-ar">عيادة الابتسامة التجريبية</div>', $html);
        $this->assertStringNotContainsString('<img src="data:image/png;base64,'.base64_encode('logo'), $html);
        // The identity record says where the details came from, nothing stronger.
        $this->assertContains('مصدر بيانات المريض / Source of patient details ورقة الفحص · Examination sheet', $this->rows($html, 'identity'));

        foreach (['fingerprint', 'بصمة', 'digital signature', 'توقيع رقمي', 'توقيع إلكتروني', 'electronic signature', 'verified identity', 'biometric'] as $word) {
            $this->assertStringNotContainsStringIgnoringCase($word, $html);
        }
    }

    public function test_sequential_layout_puts_all_arabic_first_and_a_logo_keeps_its_proportions(): void
    {
        $html = app(ConsentPdf::class)->html(self::snapshot(layout: 'sequential'), CarbonImmutable::parse('2026-12-19T10:10:00Z'), 'DCV-7K2M9QXH4T', self::SIGNATURE_PNG, 'logo-bytes');
        $this->assertLessThan(strpos($html, 'A <strong>root canal'), strpos($html, 'قرأت النص'));
        $this->assertStringNotContainsString('class="block"', $html);
        $this->assertStringContainsString('<img src="data:image/png;base64,'.base64_encode('logo-bytes').'" alt="" style="max-height: 18mm;">', $html);
        $this->assertStringContainsString('.brand img { max-width: 120mm; width: auto; height: auto; }', $html);
    }

    /** @param  array<int, array<string, mixed>>  $procedures */
    private static function withProcedures(array $procedures, array $clinic = []): FinalSnapshot
    {
        $s = self::snapshot();
        $doc = $s->document;
        $doc['header']['procedures'] = $procedures;
        $doc['header']['clinic'] = [...$doc['header']['clinic'], ...$clinic];

        return new FinalSnapshot($doc, $s->documentSha256, $s->signatory, $s->doctor, $s->clinic, $s->identity, $s->templateVersions, $s->logo);
    }

    public function test_tooth_charts_shade_the_teeth_marked_for_the_procedures(): void
    {
        $html = $this->html(self::withProcedures([
            ['name_ar' => 'علاج عصب', 'name_en' => 'Root canal treatment', 'placeholders' => ['tooth' => '36, 37']],
            ['name_ar' => 'تاج', 'name_en' => 'Crown', 'placeholders' => ['tooth' => '21, 11, 55']],
        ]));
        $doc = new \DOMDocument;
        @$doc->loadHTML('<?xml encoding="utf-8"?>'.$html);
        $shaded = function (string $id) use ($doc): array {
            $chart = $doc->getElementById($id);
            $this->assertNotNull($chart, "#{$id} is on the page");
            $out = [];
            foreach ($chart->getElementsByTagName('span') as $span) {
                if ($span->getAttribute('class') === 't on') {
                    $out[] = (int) $span->textContent;
                }
            }

            return $out;
        };
        // Drawn from the patient's view: the upper right quadrant (18 … 11) first, then 21 … 28, then the lower jaw.
        $this->assertSame([11, 21, 36, 37], $shaded('chart-permanent'));
        $this->assertSame([55], $shaded('chart-primary'));
        $this->assertStringContainsString('<strong class="ltr">11, 21, 36, 37</strong>', $html);
        $this->assertContains('رقم الملف الطبي Medical file no. F-7781 رقم السن Tooth No. 11, 21, 36, 37, 55', $this->rows($html, 'patient'));
        $this->assertLessThan(strpos($html, '>11</span>'), strpos($html, '>18</span>'));

        // Each tooth is drawn with its outline (the app's shapes), the lower jaw flipped, and the form's occlusal mark.
        $this->assertSame(['incisor', 'canine', 'premolar', 'premolar', 'molar', 'molar', 'molar'], array_map(ToothGlyph::kind(...), [11, 13, 14, 25, 36, 48, 54]));
        $this->assertTrue(ToothGlyph::upper(21));
        $this->assertFalse(ToothGlyph::upper(36));
        $this->assertStringStartsWith('M3,22 C2,15', ToothGlyph::outline(16));
        $this->assertStringStartsWith('M3,14 C2,21', ToothGlyph::outline(36));
        $this->assertStringContainsString('<path d="'.ToothGlyph::outline(36).'" fill="#12467a"', $html);
        $this->assertStringContainsString('<path d="'.ToothGlyph::outline(46).'" fill="#ffffff"', $html);
        $this->assertSame(52, substr_count($html, 'class="occl"'));

        // Only the dentition that has a marked tooth is drawn; no tooth, no chart.
        $html = $this->html(self::withProcedures([['name_ar' => 'تاج', 'name_en' => 'Crown', 'placeholders' => ['tooth' => '46']]]));
        $this->assertStringContainsString('id="chart-permanent"', $html);
        $this->assertStringNotContainsString('id="chart-primary"', $html);
        $html = $this->html(self::withProcedures([['name_ar' => 'تنظيف', 'name_en' => 'Cleaning', 'placeholders' => ['area' => 'الفك العلوي']]]));
        $this->assertStringNotContainsString('class="chart', $html);
        $this->assertStringNotContainsString('Tooth No.', $html);
    }

    public function test_template_fields_print_under_their_procedure_like_the_paper_form(): void
    {
        $option = fn (string $key, string $ar, string $en, bool $checked = false): array => ['key' => $key, 'label_ar' => $ar, 'label_en' => $en, 'checked' => $checked];
        $html = $this->html(self::withProcedures([[
            'name_ar' => 'زراعة غرسة سنية', 'name_en' => 'Implant placement', 'placeholders' => ['tooth' => '36'],
            'fields' => [
                ['key' => 'medical_history', 'type' => 'checkboxes', 'label_ar' => 'التاريخ الطبي', 'label_en' => 'Medical History',
                    'options' => [$option('diabetes', 'سكري', 'Diabetes', true), $option('smoking', 'تدخين', 'Smoking')], 'other' => 'ربو <b>', 'text' => null],
                ['key' => 'appliance', 'type' => 'choice', 'label_ar' => 'نوع التقويم', 'label_en' => 'Appliance',
                    'options' => [$option('fixed', 'ثابت', 'Fixed'), $option('removable', 'متحرك', 'Removable', true)], 'other' => null, 'text' => null],
                ['key' => 'implant_system', 'type' => 'text', 'label_ar' => 'مقاس / نظام الزرعة', 'label_en' => 'Implant size / system',
                    'options' => [], 'other' => null, 'text' => '4.1 x 10 mm'],
                ['key' => 'duration', 'type' => 'text', 'label_ar' => 'المدة التقديرية', 'label_en' => 'Estimated duration',
                    'options' => [], 'other' => null, 'text' => null],
            ],
        ]]));

        $rows = $this->rows($html, 'undersigned');
        $this->assertCount(2, $rows);
        $this->assertStringContainsString('Implant placement — Tooth 36 Medical History: Diabetes Smoking Other (ربو <b>) Appliance: Fixed Removable Implant size / system: 4.1 x 10 mm Estimated duration:', $rows[1]);
        $this->assertStringContainsString('زراعة غرسة سنية — السن 36 التاريخ الطبي: سكري تدخين أخرى (ربو <b>) نوع التقويم: ثابت متحرك مقاس / نظام الزرعة: 4.1 x 10 mm المدة التقديرية:', $rows[1]);
        // A Latin value in the Arabic cell keeps its own order («4.1 x 10 mm», not «x 10 mm 4.1»); an Arabic one stays RTL.
        $this->assertStringContainsString('<span class="pf-text ltr">4.1 x 10 mm</span>', $html);
        $this->assertStringContainsString('<span class="pf-text">ربو &lt;b&gt;</span>', $html);
        // Every option has its box; the ticked ones (and a written Other) are filled, in each language's cell.
        $this->assertStringContainsString('<span class="opt"><span class="cb on"></span>Diabetes</span>', $html);
        $this->assertStringContainsString('<span class="opt"><span class="cb"></span>Smoking</span>', $html);
        $this->assertStringContainsString('<span class="opt"><span class="cb on"></span>متحرك</span>', $html);
        $this->assertStringContainsString('<span class="opt"><span class="cb"></span>ثابت</span>', $html);
        $this->assertStringContainsString('<span class="pf-label">Medical History:</span>', $html);
        $this->assertStringContainsString('<span class="pf-label">التاريخ الطبي:</span>', $html);
        $this->assertSame(2, substr_count($html, 'class="pf-blank"'), 'An empty text field is a blank line, once per language.');
        $this->assertStringContainsString('ربو &lt;b&gt;', $html);

        // A document signed before fields existed has none.
        $this->assertStringNotContainsString('class="pf"', $this->html(self::snapshot()));
    }

    public function test_a_general_consents_fields_print_in_its_declaration_area(): void
    {
        $option = fn (string $key, string $ar, string $en, bool $checked = false): array => ['key' => $key, 'label_ar' => $ar, 'label_en' => $en, 'checked' => $checked];
        $html = $this->html(self::snapshot(header: [
            'title_ar' => 'إقرار تصوير الأسنان', 'title_en' => 'Dental Photography and Clinical Imaging Consent', 'procedures' => [],
            'fields' => [
                ['key' => 'uses', 'type' => 'checkboxes', 'label_ar' => 'الاستخدامات المسموح بها', 'label_en' => 'Permitted uses',
                    'options' => [$option('record', 'الملف الطبي والعلاج فقط', 'Medical record and treatment only', true), $option('face', 'النشر مع إظهار الوجه', 'Publication showing the face')],
                    'other' => null, 'text' => null],
                ['key' => 'note', 'type' => 'text', 'label_ar' => 'ملاحظة', 'label_en' => 'Note', 'options' => [], 'other' => null, 'text' => 'Case 12-B'],
            ],
        ]));

        $rows = $this->rows($html, 'undersigned');
        $this->assertCount(2, $rows, 'The undersigned row, then the fields; no procedures row.');
        $this->assertStringNotContainsString('My Physician Has Scheduled Me', $html);
        $this->assertStringContainsString('Permitted uses: Medical record and treatment only Publication showing the face Note: Case 12-B', $rows[1]);
        $this->assertStringContainsString('الاستخدامات المسموح بها: الملف الطبي والعلاج فقط النشر مع إظهار الوجه ملاحظة: Case 12-B', $rows[1]);
        $this->assertStringContainsString('<tr class="gf">', $html);
        $this->assertStringContainsString('<span class="opt"><span class="cb on"></span>Medical record and treatment only</span>', $html);
        $this->assertStringContainsString('<span class="opt"><span class="cb"></span>Publication showing the face</span>', $html);
        $this->assertStringContainsString('<span class="opt"><span class="cb on"></span>الملف الطبي والعلاج فقط</span>', $html);
        $this->assertStringContainsString('<span class="opt"><span class="cb"></span>النشر مع إظهار الوجه</span>', $html);
        $this->assertStringContainsString('<span class="pf-text ltr">Case 12-B</span>', $html);

        // No fields (another kind, or a document from before they existed): nothing.
        $this->assertStringNotContainsString('class="gf"', $this->html(self::snapshot(header: ['fields' => []])));
        $this->assertStringNotContainsString('class="gf"', $this->html(self::snapshot()));
    }

    public function test_the_clinic_header_has_the_city_and_licence_when_the_clinic_has_them(): void
    {
        $html = $this->html(self::withProcedures([], ['city' => 'الرياض', 'licence_no' => 'TEST-LIC-77']));
        $this->assertStringContainsString('<span class="label">المدينة / الفرع:</span> الرياض', $html);
        $this->assertStringContainsString('<span class="label">License:</span> TEST-LIC-77', $html);
        $this->assertStringNotContainsString('1- My Physician', $html, 'No procedures, no procedure line.');
        $this->assertStringNotContainsString('City / Branch', $this->html(self::snapshot()));
    }

    public function test_markup(): void
    {
        $this->assertSame('', PdfMarkup::html(null));
        $this->assertSame('<p>a<br>b</p><p>c</p>', PdfMarkup::html("a\nb\n\nc"));
        $this->assertSame('<p>x</p><ul><li><strong>y</strong></li></ul><p>z &amp; &lt;b&gt;</p>', PdfMarkup::html("x\n- **y**\nz & <b>"));
    }
}
