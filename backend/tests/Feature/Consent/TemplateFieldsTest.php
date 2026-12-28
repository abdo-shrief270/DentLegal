<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Library\Import\TemplateImporter;
use App\Modules\Consent\Library\SectionData;
use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\ConsentProcedure;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Models\TemplateSection;
use App\Modules\Consent\Models\TemplateVersion;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use Tests\TestCase;

/**
 * Template-defined form fields, end to end: the `@field` block of docs/dental-consent-template-format.md, the library
 * API, `procedures.*.fields` of `POST /dc/consents` and the resolved `header.procedures[].fields` (docs/dental-consent-api.md
 * §5, §8). Synthetic.
 */
class TemplateFieldsTest extends TestCase
{
    use ConsentRecordFixtures;

    private const HEAD = <<<'TXT'
        @template
        code: TEST-FIELDS
        kind: procedure
        specialty: endodontics
        procedure: ENDO-RCT
        title_ar: نموذج تجريبي
        title_en: Test template

        TXT;

    private const SECTION = <<<'TXT'

        @section
        type: description
        [ar]
        نص تجريبي.
        [en]
        Synthetic text.

        TXT;

    private const FIELDS = <<<'TXT'
        @field
        key: medical_history
        type: checkboxes
        label_ar: التاريخ الطبي
        label_en: Medical History
        option: diabetes | سكري | Diabetes
        option: smoking | تدخين | Smoking
        other: yes

        @field
        key: appliance
        type: choice
        label_ar: نوع التقويم
        label_en: Appliance
        required: yes
        option: fixed | ثابت | Fixed
        option: removable | متحرك / مثبت | Removable / retainer

        @field
        key: implant_system
        type: text
        label_ar: مقاس / نظام الزرعة
        label_en: Implant size / system

        TXT;

    /** The definitions FIELDS stores. */
    private static function definitions(): array
    {
        $o = fn (string $key, string $ar, string $en): array => ['key' => $key, 'label_ar' => $ar, 'label_en' => $en];

        return [
            ['key' => 'medical_history', 'type' => 'checkboxes', 'label_ar' => 'التاريخ الطبي', 'label_en' => 'Medical History', 'required' => false, 'other' => true,
                'options' => [$o('diabetes', 'سكري', 'Diabetes'), $o('smoking', 'تدخين', 'Smoking')]],
            ['key' => 'appliance', 'type' => 'choice', 'label_ar' => 'نوع التقويم', 'label_en' => 'Appliance', 'required' => true, 'other' => false,
                'options' => [$o('fixed', 'ثابت', 'Fixed'), $o('removable', 'متحرك / مثبت', 'Removable / retainer')]],
            ['key' => 'implant_system', 'type' => 'text', 'label_ar' => 'مقاس / نظام الزرعة', 'label_en' => 'Implant size / system', 'required' => false, 'other' => false,
                'options' => []],
        ];
    }

    protected function setUp(): void
    {
        parent::setUp();
        $this->setUpConsentWorld();
    }

    private function importer(): TemplateImporter
    {
        return app(TemplateImporter::class);
    }

    /** @return array<int, list<string>> errors by line */
    private function errors(string $text): array
    {
        $byLine = [];
        foreach ($this->importer()->validate($text)->errors as $e) {
            $byLine[$e['line']][] = $e['message'];
        }

        return $byLine;
    }

    /** A new published version of [procedure]'s template with the same sections and [fields]. */
    private function publishFields(Procedure $procedure, array $fields): TemplateVersion
    {
        $library = app(TemplateLibrary::class);
        $template = ConsentTemplate::query()->where('procedure_id', $procedure->id)->firstOrFail();
        $draft = $library->newVersion($template);
        $sections = TemplateSection::query()->where('version_id', $draft->id)->orderBy('ordinal')->get()
            ->map(fn (TemplateSection $s) => SectionData::fromModel($s))->values()->all();
        $library->replaceSections($draft, $sections, null, $fields);

        return $this->publishVersion($draft->refresh());
    }

    public function test_fields_load_onto_the_draft_and_are_replaced_like_sections(): void
    {
        $this->procedureOf($this->specialty('endodontics'), 'ENDO-RCT');
        $report = $this->importer()->import(self::HEAD.self::FIELDS.self::SECTION);
        $this->assertSame([], $report->errors);
        $v1 = TemplateVersion::query()->findOrFail($report->versionId);
        $this->assertEquals(self::definitions(), $v1->fields);

        // Re-import replaces the draft's fields; a file without fields clears them.
        $again = $this->importer()->import(self::HEAD.self::SECTION);
        $this->assertSame($v1->id, $again->versionId);
        $this->assertSame([], $v1->refresh()->fields);

        // Published: untouched; the next import is a new draft with the file's fields, and they count in the hash.
        $this->importer()->import(self::HEAD.self::FIELDS.self::SECTION);
        $published = $this->publishVersion($v1->refresh());
        $sections = [SectionData::fromModel(TemplateSection::query()->where('version_id', $v1->id)->sole())];
        $this->assertNotSame(TemplateLibrary::contentHash($sections), $published->content_hash);
        $this->assertSame(TemplateLibrary::contentHash($sections, self::definitions()), $published->content_hash);
        $v2 = TemplateVersion::query()->findOrFail($this->importer()->import(self::HEAD.self::SECTION)->versionId);
        $this->assertSame(2, $v2->version_no);
        $this->assertSame([], $v2->fields);
        $this->assertEquals(self::definitions(), $published->refresh()->fields);

        // A draft made in the portal copies the latest version's fields.
        $template = ConsentTemplate::query()->where('code', 'TEST-FIELDS')->firstOrFail();
        TemplateVersion::query()->whereKey($v2->id)->delete();
        $this->assertEquals(self::definitions(), app(TemplateLibrary::class)->newVersion($template)->fields);
    }

    public function test_field_errors_carry_their_line_numbers(): void
    {
        $this->procedureOf($this->specialty('endodontics'), 'ENDO-RCT');
        $at = fn (string $field): array => $this->errors(self::HEAD.$field.self::SECTION);
        // HEAD is 7 lines, so a field block starts on line 8: @field on 8, its first key on 9.
        $block = fn (array $lines): string => "@field\n".implode("\n", $lines)."\n";
        $valid = ['key: history', 'type: checkboxes', 'label_ar: التاريخ', 'label_en: History', 'option: a | أ | A'];

        $this->assertSame([], $at($block([...$valid])));
        $this->assertSame(['المفتاح «colour» غير معروف هنا؛ المسموح: key، type، label_ar، label_en، required، other، option.'], $at($block([...$valid, 'colour: red']))[14]);
        $this->assertSame(['«type» مكرر.'], $at($block([...$valid, 'type: choice']))[14]);
        $this->assertSame(['@field يحتاج إلى «label_en».'], $at($block(['key: history', 'type: checkboxes', 'label_ar: التاريخ', 'option: a | أ | A']))[8]);
        $this->assertSame(['«type» يجب أن يكون أحد: checkboxes، choice، text.'], $at($block(['key: history', 'type: radio', 'label_ar: التاريخ', 'label_en: History']))[10]);
        $this->assertStringStartsWith('مفتاح الحقل حتى 40 حرفًا', $at($block(['key: Medical-History', ...array_slice($valid, 1)]))[9][0]);
        $this->assertStringStartsWith('الخيار يُكتب هكذا', $at($block([...$valid, 'option: b | ب']))[14][0]);
        $this->assertSame(['الخيار «a» مكرر في هذا الحقل.'], $at($block([...$valid, 'option: a | ب | B']))[14]);
        $this->assertSame(['العنوان «A» مكرر في هذا الحقل.'], $at($block([...$valid, 'option: b | ب | A']))[14]);
        $this->assertStringContainsString('وليس «other»', $at($block([...$valid, 'option: other | أخرى | Other']))[14][0]);
        $this->assertSame(['العنوان العربي لا يحتوي على حروف عربية.'], $at($block(['key: h', 'type: text', 'label_ar: History', 'label_en: History']))[11]);
        $this->assertSame(['العنوان الإنجليزي لا يحتوي على حروف لاتينية.'], $at($block(['key: h', 'type: text', 'label_ar: التاريخ', 'label_en: التاريخ']))[12]);
        $this->assertSame(['النسب المئوية غير مسموحة: صِف المخاطر وصفًا نوعيًا.'], $at($block([...$valid, 'option: b | نجاح مرتفع | 95% success']))[14]);
        $this->assertStringStartsWith('العنوان نص عادي', $at($block(['key: h', 'type: text', 'label_ar: **التاريخ**', 'label_en: History']))[11][0]);
        $this->assertSame(['الحقل النصي (text) لا خيارات له.'], $at($block(['key: h', 'type: text', 'label_ar: التاريخ', 'label_en: History', 'option: a | أ | A']))[13]);
        $this->assertSame(['الحقل النصي (text) لا يقبل «other».'], $at($block(['key: h', 'type: text', 'label_ar: التاريخ', 'label_en: History', 'other: yes']))[13]);
        $this->assertStringStartsWith('حقل choice يحتاج إلى خيارين', $at($block(['key: h', 'type: choice', 'label_ar: التاريخ', 'label_en: History', 'option: a | أ | A']))[8][0]);
        $this->assertSame([], $at($block(['key: h', 'type: choice', 'label_ar: التاريخ', 'label_en: History', 'option: a | أ | A', 'other: yes'])));
        $this->assertStringStartsWith('حقل checkboxes يحتاج إلى خيار', $at($block(['key: h', 'type: checkboxes', 'label_ar: التاريخ', 'label_en: History']))[8][0]);
        $this->assertSame(['«required» يجب أن يكون yes أو no.'], $at($block([...$valid, 'required: maybe']))[14]);
        $this->assertSame(['[ar] مكانه داخل @section.'], $at($block([...$valid, '[ar]', 'نص']))[14]);
        $this->assertSame(['الحقل «history» مكرر في هذا النموذج.'], $at($block([...$valid])."\n".$block([...$valid]))[16]);

        // Only a procedure or a general template has fields.
        $general = str_replace(['kind: procedure', "specialty: endodontics\n", "procedure: ENDO-RCT\n"], ['kind: general', '', ''], self::HEAD);
        $this->assertSame([], $this->errors($general.$block([...$valid]).self::SECTION));
        $ga = str_replace(['TEST-FIELDS', 'kind: general'], ['TEST-GA-FIELDS', 'kind: ga'], $general);
        $this->assertSame(['@field للنماذج من النوع procedure أو general فقط: يملؤه الطبيب لكل إجراء أو للإقرار العام.'], $this->errors($ga.$block([...$valid]).self::SECTION)[6]);
    }

    public function test_the_library_api_serves_the_fields(): void
    {
        $version = $this->publishFields($this->rct, self::definitions());

        $row = collect($this->getJson('/api/v1/dc/procedures?specialty_id='.$this->rct->specialty_id, $this->headers())->assertOk()->json('data'))
            ->firstWhere('id', $this->rct->id);
        $this->assertSame(self::definitions(), $row['fields']);
        $this->assertSame(['key', 'type', 'label_ar', 'label_en', 'required', 'other', 'options'], array_keys($row['fields'][0]));
        $templateId = $row['template_id'];
        $this->assertSame(self::definitions(), $this->getJson("/api/v1/dc/templates/{$templateId}", $this->headers())->assertOk()->json('data.version.fields'));
        $other = collect($this->getJson('/api/v1/dc/procedures?specialty_id='.$this->extraction->specialty_id, $this->headers())->json('data'))
            ->firstWhere('id', $this->extraction->id);
        $this->assertSame([], $other['fields']);

        // The portal shows them read-only.
        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'dc-fields-admin@dentlegal.test', 'password' => 'password-123']);
        $admin->assignRole('super_admin');
        $admin->forceFill(['two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()])->save();
        $this->app['auth']->forgetGuards();
        $this->flushSession();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/'])
            ->actingAs($admin->refresh(), 'web')->withSession([DashboardAuthController::PASSED => time()]);
        $this->getJson("/api/v1/admin/dc/versions/{$version->id}")->assertOk()->assertJsonPath('data.fields', self::definitions());
    }

    public function test_answers_are_stored_normalised_and_the_preview_resolves_them(): void
    {
        $this->publishFields($this->rct, self::definitions());
        $data = $this->createConsent(['procedures' => [
            ['procedure_id' => $this->rct->id, 'placeholders' => ['tooth' => '36'], 'fields' => [
                'medical_history' => ['options' => ['smoking', 'diabetes', 'smoking'], 'other' => '  ربو  '],
                'appliance' => 'fixed',
                'implant_system' => ' 4.1 x 10 mm ',
            ]],
            ['procedure_id' => $this->extraction->id, 'placeholders' => ['tooth' => '48']],
        ]])->assertCreated()->json('data');

        $stored = ConsentProcedure::query()->where('consent_id', $data['id'])->orderBy('ordinal')->get();
        $this->assertEquals([
            'medical_history' => ['options' => ['diabetes', 'smoking'], 'other' => 'ربو'],
            'appliance' => ['option' => 'fixed', 'other' => null],
            'implant_system' => '4.1 x 10 mm',
        ], $stored[0]->fields);
        $this->assertSame([], $stored[1]->fields);
        $this->assertSame('{}', (string) \DB::table('consent_procedures')->where('id', $stored[1]->id)->value('fields'));
        $this->assertSame(self::definitions(), $data['procedures'][0]['template_fields']);
        $this->assertEquals(['appliance' => ['option' => 'fixed', 'other' => null]], array_intersect_key($data['procedures'][0]['fields'], ['appliance' => 1]));

        $header = $this->postJson("/api/v1/dc/consents/{$data['id']}/preview", [], $this->headers())->assertOk()->json('data.header');
        $fields = $header['procedures'][0]['fields'];
        $this->assertSame(['key', 'type', 'label_ar', 'label_en', 'options', 'other', 'text'], array_keys($fields[0]));
        $this->assertSame([
            ['key' => 'diabetes', 'label_ar' => 'سكري', 'label_en' => 'Diabetes', 'checked' => true],
            ['key' => 'smoking', 'label_ar' => 'تدخين', 'label_en' => 'Smoking', 'checked' => true],
        ], $fields[0]['options']);
        $this->assertSame(['ربو', null], [$fields[0]['other'], $fields[0]['text']]);
        $this->assertSame([true, false], array_column($fields[1]['options'], 'checked'));
        $this->assertSame([[], null, '4.1 x 10 mm'], [$fields[2]['options'], $fields[2]['other'], $fields[2]['text']]);
        $this->assertSame([], $header['procedures'][1]['fields']);
    }

    public function test_answers_are_checked_against_the_template(): void
    {
        $this->publishFields($this->rct, self::definitions());
        $codes = function (array $fields): array {
            $response = $this->createConsent(['procedures' => [['procedure_id' => $this->rct->id, 'fields' => $fields]]])->assertUnprocessable();

            return $response->json('error.details.codes') ?? [];
        };
        $p = 'procedures.0.fields';

        $this->assertSame(["{$p}.appliance" => ['field_required']], $codes([]));
        $this->assertSame(["{$p}.colour" => ['unknown_field']], $codes(['appliance' => 'fixed', 'colour' => 'red']));
        $this->assertSame(["{$p}.appliance.option" => ['unknown_option']], $codes(['appliance' => 'ceramic']));
        $this->assertSame(["{$p}.appliance.other" => ['other_not_allowed']], $codes(['appliance' => ['other' => 'خزفي']]));
        $this->assertSame(["{$p}.medical_history.options.1" => ['unknown_option']], $codes(['appliance' => 'fixed', 'medical_history' => ['diabetes', 'asthma']]));
        $this->assertSame(["{$p}.medical_history.other" => ['other_too_long']], $codes(['appliance' => 'fixed', 'medical_history' => ['other' => str_repeat('س', 81)]]));
        $this->assertSame(["{$p}.medical_history" => ['answer_invalid']], $codes(['appliance' => 'fixed', 'medical_history' => 'diabetes']));
        $this->assertSame(["{$p}.implant_system" => ['answer_too_long']], $codes(['appliance' => 'fixed', 'implant_system' => str_repeat('x', 121)]));
        $this->assertSame(["{$p}.implant_system" => ['answer_invalid']], $codes(['appliance' => 'fixed', 'implant_system' => ['x']]));
        $this->assertSame([$p => ['fields_invalid']], $codes(['fixed']));
        $this->createConsent(['procedures' => [['procedure_id' => $this->rct->id, 'fields' => ['appliance' => ['option' => 'removable']]]]])->assertCreated();

        // A choice with Other takes one or the other, never both.
        $withOther = self::definitions();
        $withOther[1]['other'] = true;
        $this->publishFields($this->rct, $withOther);
        $this->assertSame(["{$p}.appliance" => ['one_choice_only']], $codes(['appliance' => ['option' => 'fixed', 'other' => 'خزفي']]));
        $this->createConsent(['procedures' => [['procedure_id' => $this->rct->id, 'fields' => ['appliance' => ['other' => 'خزفي']]]]])->assertCreated();
        // An empty Other doesn't answer a required field.
        $this->assertSame(["{$p}.appliance" => ['field_required']], $codes(['appliance' => ['other' => '  ']]));
    }
}
