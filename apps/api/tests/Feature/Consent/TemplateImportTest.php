<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Library\Import\TemplateImporter;
use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\DentalSpecialty;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Models\TemplateSection;
use App\Modules\Consent\Models\TemplateVersion;
use Database\Seeders\ConsentDemoTemplateSeeder;
use Database\Seeders\ConsentLibrarySeeder;
use Database\Seeders\DatabaseSeeder;
use Tests\TestCase;

/** Plan C3.4: the template file format (docs/dental-consent-template-format.md), its validator, loader and seeders. */
class TemplateImportTest extends TestCase
{
    use LibraryFixtures;

    private const VALID = <<<'TXT'
        # Synthetic test template.
        @template
        code: TEST-RCT
        kind: procedure
        specialty: endodontics
        procedure: ENDO-RCT
        title_ar: نموذج تجريبي
        title_en: Test template
        layout: sequential

        @section
        type: description
        edit_policy: addition_only
        mandatory: yes

        [ar]
        **نص تجريبي.**

        يشمل العلاج السن رقم {{tooth}}.
        [en]
        **Synthetic text.**

        The treatment covers tooth {{tooth}}.

        @section
        type: local_anaesthesia
        condition: local_anaesthesia
        [ar]
        - ملاحظة تجريبية.
        [en]
        - A synthetic note.
        TXT;

    private function importer(): TemplateImporter
    {
        return app(TemplateImporter::class);
    }

    /** @return array<int, list<string>> errors by line */
    private function errors(string $text): array
    {
        $report = $this->importer()->validate($text);
        $byLine = [];
        foreach ($report->errors as $e) {
            $byLine[$e['line']][] = $e['message'];
        }

        return $byLine;
    }

    private function catalogue(): Procedure
    {
        return $this->procedureOf($this->specialty('endodontics'), 'ENDO-RCT');
    }

    public function test_a_valid_file_round_trips_into_a_draft(): void
    {
        $procedure = $this->catalogue();
        $report = $this->importer()->import(self::VALID);

        $this->assertSame([], $report->errors);
        $this->assertSame([], $report->warnings);
        $this->assertTrue($report->created);
        $template = ConsentTemplate::query()->where('code', 'TEST-RCT')->firstOrFail();
        $this->assertSame(TemplateKind::Procedure, $template->kind);
        $this->assertSame($procedure->id, $template->procedure_id);
        $this->assertSame($procedure->specialty_id, $template->specialty_id);
        $this->assertTrue($template->selectable);
        $this->assertNull($template->current_version_id);

        $version = $this->version($template, 1);
        $this->assertSame($report->versionId, $version->id);
        $this->assertSame('draft', $version->status->value);
        $this->assertSame('sequential', $version->layout->value);
        $sections = TemplateSection::query()->where('version_id', $version->id)->orderBy('ordinal')->get();
        $this->assertCount(2, $sections);
        $this->assertSame("**نص تجريبي.**\n\nيشمل العلاج السن رقم {{tooth}}.", $sections[0]->body_ar);
        $this->assertSame("**Synthetic text.**\n\nThe treatment covers tooth {{tooth}}.", $sections[0]->body_en);
        $this->assertSame(['description', 'addition_only', true, 'always'], [$sections[0]->section_type->value, $sections[0]->edit_policy->value, $sections[0]->mandatory, $sections[0]->condition->value]);
        $this->assertSame(['local_anaesthesia', 'locked', false, 'local_anaesthesia'], [$sections[1]->section_type->value, $sections[1]->edit_policy->value, $sections[1]->mandatory, $sections[1]->condition->value]);

        // Re-importing replaces the draft in place; CRLF line endings read the same.
        $again = $this->importer()->import(str_replace("\n", "\r\n", str_replace('A synthetic note.', 'A revised note.', self::VALID)));
        $this->assertTrue($again->ok());
        $this->assertSame($version->id, $again->versionId);
        $this->assertSame('- A revised note.', TemplateSection::query()->where('version_id', $version->id)->where('ordinal', 2)->value('body_en'));
    }

    public function test_the_loader_never_touches_a_published_version(): void
    {
        $this->catalogue();
        $this->importer()->import(self::VALID);
        $template = ConsentTemplate::query()->where('code', 'TEST-RCT')->firstOrFail();
        $v1 = $this->publishVersion($this->version($template, 1));

        $report = $this->importer()->import(str_replace(['Synthetic text', 'Test template'], ['Changed text', 'Changed title'], self::VALID));
        $this->assertTrue($report->ok());
        $this->assertContains('النموذج معتمد: تبقى عناوينه كما هي؛ غيّرها من البوابة.', array_column($report->warnings, 'message'));

        $v2 = TemplateVersion::query()->findOrFail($report->versionId);
        $this->assertSame([2, 'draft'], [$v2->version_no, $v2->status->value]);
        $this->assertSame('published', $v1->refresh()->status->value);
        $this->assertStringContainsString('Synthetic text', (string) TemplateSection::query()->where('version_id', $v1->id)->where('ordinal', 1)->value('body_en'));
        $this->assertStringContainsString('Changed text', (string) TemplateSection::query()->where('version_id', $v2->id)->where('ordinal', 1)->value('body_en'));
        $this->assertSame('Test template', $template->refresh()->title_en);
        $this->assertSame($v1->id, $template->current_version_id);

        // A dry run checks against the library and writes nothing.
        $dry = $this->importer()->import(self::VALID, dryRun: true);
        $this->assertTrue($dry->ok());
        $this->assertNull($dry->versionId);
        $this->assertSame(2, TemplateVersion::query()->where('template_id', $template->id)->count());
    }

    public function test_syntax_errors_carry_their_line_numbers(): void
    {
        $this->assertSame(['يجب أن يبدأ الملف بـ @template.'], $this->errors("code: X\n@template\n")[1]);

        $text = <<<'TXT'
            @template
            code: lower case
            kind: surgery
            colour: blue
            title_ar: نموذج
            title_ar: مكرر
            this line is wrong
            [ar]

            @section
            type: risks
            mandatory: maybe
            dedupe_key: Not Valid
            [ar]
            نص تجريبي.
            [ar]
            @template
            TXT;
        $errors = $this->errors($text);

        $this->assertSame([1, 2, 3, 4, 6, 7, 8, 10, 12, 13, 16, 17], array_keys($errors));
        $this->assertStringContainsString('يحتاج إلى «title_en»', implode(' ', $errors[1]));
        $this->assertStringContainsString('حروف لاتينية كبيرة', $errors[2][0]);
        $this->assertStringContainsString('«kind» يجب أن يكون أحد', $errors[3][0]);
        $this->assertStringContainsString('المفتاح «colour» غير معروف', $errors[4][0]);
        $this->assertStringContainsString('مكرر', $errors[6][0]);
        $this->assertStringContainsString('المتوقع «key: value»', $errors[7][0]);
        $this->assertStringContainsString('مكانه داخل @section', $errors[8][0]);
        $this->assertStringContainsString('yes أو no', $errors[12][0]);
        $this->assertStringContainsString('dedupe_key', $errors[13][0]);
        $this->assertStringContainsString('لهذا القسم نص [ar] بالفعل', $errors[16][0]);
        $this->assertStringContainsString('@template واحد فقط', $errors[17][0]);
        $this->assertStringContainsString('يحتاج إلى نص [en]', $errors[10][0]); // reported at its @section line
    }

    public function test_content_rules_point_at_the_offending_line(): void
    {
        $this->catalogue();
        $lines = explode("\n", self::VALID);
        $this->assertSame('يشمل العلاج السن رقم {{tooth}}.', $lines[18]);
        $this->assertSame('The treatment covers tooth {{tooth}}.', $lines[22]);
        /** @param array<int, string> $replace file line => new text */
        $with = function (array $replace) use ($lines): string {
            $copy = $lines;
            foreach ($replace as $line => $text) {
                $copy[$line - 1] = $text;
            }

            return implode("\n", $copy);
        };

        $cases = [
            [[23 => 'Pain happens in 10% of cases.'], 23, 'النسب المئوية غير مسموحة'],
            [[23 => 'Pain happens in % 10 of cases.'], 23, 'النسب المئوية غير مسموحة'],
            [[19 => 'يحدث الألم في ١٠٪ من الحالات.'], 19, 'النسب المئوية غير مسموحة'],
            [[19 => 'يحدث الألم بنسبة 5 بالمئة.'], 19, 'النسب المئوية غير مسموحة'],
            [[23 => 'Nerve injury affects 1 in 1000 patients.'], 23, 'معدلات المخاطر الرقمية'],
            [[19 => 'تحدث الإصابة في 1 من كل 1000 مريض.'], 19, 'معدلات المخاطر الرقمية'],
            [[23 => 'Write {{patient}} here.'], 23, 'حقل غير معروف {{patient}}'],
            [[23 => 'Write {{tooth here.'], 23, 'حقل غير مغلق'],
            [[23 => 'This is **bold.'], 23, 'النص الغامق غير مغلق'],
            [[23 => 'This is <b>bold</b>.'], 23, 'وسوم HTML غير مسموحة'],
            [[17 => 'English only.', 19 => 'English only too.'], 17, 'لا يحتوي على حروف عربية'],
            [[27 => 'condition: always'], 27, 'يحتاج الشرط local_anaesthesia'],
            [[26 => 'type: radiography'], 27, 'يحتاج الشرط radiography'],
        ];
        foreach ($cases as [$replace, $line, $message]) {
            $errors = $this->errors($with($replace));
            $this->assertArrayHasKey($line, $errors, "expected an error on line {$line} for: {$message}");
            $this->assertStringContainsString($message, implode(' | ', $errors[$line]));
        }

        // A missing language: the first section's [en] marker and text removed; reported at its @section line.
        $noEnglish = implode("\n", array_merge(array_slice($lines, 0, 19), array_slice($lines, 23)));
        $this->assertStringContainsString('يحتاج إلى نص [en]', implode(' ', $this->errors($noEnglish)[11] ?? []));
        // An empty text is reported at its marker.
        $this->assertStringContainsString('النص الإنجليزي مفقود', implode(' ', $this->errors($with([31 => '']))[30] ?? []));
    }

    public function test_template_level_rules(): void
    {
        $this->catalogue();
        $this->specialty('radiology');
        $header = fn (string $lines): string => "@template\n{$lines}\n\n@section\ntype: general\n[ar]\nنص تجريبي.\n[en]\nSynthetic text.\n";

        $errors = $this->errors($header("code: PED-GA\nkind: general\ntitle_ar: نموذج\ntitle_en: Test"));
        $this->assertStringContainsString('يجب أن يكون من النوع ga', $errors[3][0]);

        $errors = $this->errors($header("code: MOD-X\nkind: module\ntitle_ar: نموذج\ntitle_en: Test\nselectable: yes"));
        $this->assertStringContainsString('لا يمكن اختيار الوحدة منفردة', $errors[6][0]);

        $errors = $this->errors($header("code: LA-X\nkind: general\ntitle_ar: إقرار التخدير الموضعي\ntitle_en: Local anaesthesia consent"));
        $this->assertStringContainsString('وحدات فقط', $errors[3][0]);

        $errors = $this->errors($header("code: XRAY-X\nkind: general\nspecialty: radiology\ntitle_ar: نموذج\ntitle_en: Test"));
        $this->assertStringContainsString('تخصص الأشعة يضم الوحدات فقط', $errors[4][0]);

        $errors = $this->errors($header("code: P-X\nkind: procedure\nspecialty: endodontics\nprocedure: NOPE-1\ntitle_ar: نموذج\ntitle_en: Test"));
        $this->assertStringContainsString('لا يوجد إجراء بالرمز «NOPE-1»', $errors[5][0]);

        $other = $this->procedureOf($this->specialty('general'), 'GEN-X');
        $errors = $this->errors($header("code: P-Y\nkind: procedure\nspecialty: endodontics\nprocedure: {$other->code}\ntitle_ar: نموذج\ntitle_en: Test"));
        $this->assertStringContainsString('يتبع تخصصًا آخر', $errors[5][0]);

        $errors = $this->errors($header("code: P-Z\nkind: procedure\ntitle_ar: نموذج\ntitle_en: Test"));
        $this->assertNotEmpty($errors);

        // Modules may hold LA and radiography text unconditioned, and an existing code keeps its kind.
        $ok = $this->importer()->import($header("code: MOD-RAD\nkind: module\nspecialty: radiology\ntitle_ar: وحدة الأشعة\ntitle_en: Radiography module"));
        $this->assertTrue($ok->ok(), json_encode($ok->errors));
        $this->assertFalse(ConsentTemplate::query()->where('code', 'MOD-RAD')->value('selectable'));
        $errors = $this->errors($header("code: MOD-RAD\nkind: general\ntitle_ar: نموذج\ntitle_en: Test"));
        $this->assertStringContainsString('موجود بالفعل بالنوع module', $errors[3][0]);

        $retired = $this->draftTemplate(TemplateKind::General, null, 'RETIRED-X');
        app(TemplateLibrary::class)->retire($retired);
        $errors = $this->errors($header("code: RETIRED-X\nkind: general\ntitle_ar: نموذج\ntitle_en: Test"));
        $this->assertStringContainsString('موقوف', $errors[2][0]);
    }

    public function test_warnings_never_block(): void
    {
        $this->catalogue();
        $text = str_replace(
            ['The treatment covers tooth {{tooth}}.', '- A synthetic note.'],
            ['Local anaesthesia is given; an x-ray may follow. One in a thousand.', '* A synthetic note.'],
            self::VALID,
        );
        $report = $this->importer()->validate($text);

        $this->assertSame([], $report->errors);
        $messages = implode(' | ', array_column($report->warnings, 'message'));
        $this->assertStringContainsString('يذكر التخدير الموضعي', $messages);
        $this->assertStringContainsString('يذكر الأشعة', $messages);
        $this->assertStringContainsString('معدلَ خطر مكتوبًا بالكلمات', $messages);
        $this->assertStringContainsString('حقولًا مختلفة', $messages);
        $this->assertStringContainsString('اكتب النقاط بالصيغة «- »', $messages);
    }

    public function test_the_command_imports_a_file_or_a_directory(): void
    {
        $this->seed(ConsentLibrarySeeder::class);
        $dir = ConsentDemoTemplateSeeder::DIR;

        $this->artisan('dc:templates:import', ['path' => $dir, '--dry-run' => true])
            ->expectsOutputToContain('demo-ga.txt: DEMO-GA is valid.')->assertSuccessful();
        $this->assertSame(0, ConsentTemplate::query()->where('code', 'like', 'DEMO-%')->count());

        $this->artisan('dc:templates:import', ['path' => $dir])->assertSuccessful();
        $this->assertSame(6, ConsentTemplate::query()->where('code', 'like', 'DEMO-%')->count());

        $bad = tempnam(sys_get_temp_dir(), 'dc-template-');
        file_put_contents($bad, "@template\ncode: BAD\nkind: nope\n");
        $this->artisan('dc:templates:import', ['path' => $bad])
            ->expectsOutputToContain(basename($bad).':3: «kind» يجب أن يكون أحد')->assertFailed();
        unlink($bad);
        $this->artisan('dc:templates:import', ['path' => '/nonexistent/dir/x.txt'])->assertFailed();
    }

    public function test_the_seeders_load_the_catalogue_modules_and_demo_drafts_and_rerun_cleanly(): void
    {
        $this->seed(DatabaseSeeder::class);

        $this->assertSame(14, DentalSpecialty::query()->count());
        $this->assertSame(90, Procedure::query()->count());
        $radiology = DentalSpecialty::query()->where('code', 'radiology')->firstOrFail();
        $this->assertSame(0, Procedure::query()->where('specialty_id', $radiology->id)->count());
        $this->assertTrue(Procedure::query()->where('code', 'ENDO-RCT')->value('local_anaesthesia_default'));

        $modules = ConsentTemplate::query()->where('kind', 'module')->orderBy('code')->get();
        $this->assertSame(['MOD-LA-GENERAL', 'MOD-RAD-GENERAL'], $modules->pluck('code')->all());
        foreach ($modules as $module) {
            $this->assertFalse($module->selectable);
            $this->assertNull($module->current_version_id);
            $this->assertStringContainsString('Synthetic draft, not approved', (string) TemplateSection::query()
                ->whereIn('version_id', $module->versions()->select('id'))->value('body_en'));
        }
        $this->assertSame($radiology->id, $modules[1]->specialty_id);

        // The client's own forms load in every environment, as drafts only: nothing is usable for real patients until
        // the admin publishes it with both reviewers' names (§6.6).
        $library = ConsentTemplate::query()->where('kind', 'procedure')->get();
        $this->assertCount(18, $library);
        $this->assertContains('ENDO-RCT', $library->pluck('code')->all());
        $this->assertTrue($library->every(fn (ConsentTemplate $t) => $t->current_version_id === null && $t->selectable));
        // The forms' own boxes (@field): seven forms have them, none required.
        $library->load('latestDraft');
        $fieldsOf = fn (string $code): array => collect($library->firstWhere('code', $code)?->latestDraft?->fields ?? [])->pluck('key')->all();
        $this->assertSame(['medical_history', 'imaging', 'implant_system'], $fieldsOf('IMP-PLACEMENT'));
        foreach (['ORTHO-FIXED', 'ORTHO-ALIGNERS', 'ORTHO-REMOVABLE'] as $code) {
            $this->assertSame(['appliance', 'duration', 'adjunct'], $fieldsOf($code));
        }
        foreach (['GEN-EXTRACTION', 'OS-SURGICAL-EXTRACTION', 'OS-WISDOM'] as $code) {
            $this->assertSame(['procedure_type'], $fieldsOf($code));
        }
        $this->assertSame([], $fieldsOf('ENDO-RCT'));
        $this->assertSame(7, $library->filter(fn (ConsentTemplate $t) => ($t->latestDraft->fields ?? []) !== [])->count());
        $this->assertFalse($library->contains(fn (ConsentTemplate $t) => collect($t->latestDraft->fields ?? [])->contains('required', true)));
        // The dental photography consent: a general one, its permitted uses a required field.
        $photography = ConsentTemplate::query()->where('code', 'GEN-PHOTOGRAPHY')->with('latestDraft')->firstOrFail();
        $this->assertSame([TemplateKind::General, null, null, true], [$photography->kind, $photography->current_version_id, $photography->specialty_id, $photography->selectable]);
        $this->assertSame([['uses', 'checkboxes', true, 5]], array_map(fn (array $f): array => [$f['key'], $f['type'], $f['required'], count($f['options'])], $photography->latestDraft->fields));

        $this->seed(ConsentDemoTemplateSeeder::class);
        $demo = ConsentTemplate::query()->where('code', 'like', 'DEMO-%')->get()->keyBy('code');
        $this->assertEqualsCanonicalizing(['DEMO-ENDO-RCT', 'DEMO-GEN-EXTRACTION', 'DEMO-PERIO-DEEP-CLEANING', 'DEMO-GA', 'DEMO-WITHDRAWAL', 'DEMO-ADDENDUM'], $demo->keys()->all());
        $this->assertSame(TemplateKind::Ga, $demo['DEMO-GA']->kind);
        // §12.3: the server picks the withdrawal and addendum templates; they are never offered in the library.
        $this->assertSame(TemplateKind::Withdrawal, $demo['DEMO-WITHDRAWAL']->kind);
        $this->assertSame(TemplateKind::Addendum, $demo['DEMO-ADDENDUM']->kind);
        $this->assertFalse($demo['DEMO-WITHDRAWAL']->selectable);
        $this->assertFalse($demo['DEMO-ADDENDUM']->selectable);
        $this->assertTrue($demo->every(fn (ConsentTemplate $t) => $t->current_version_id === null));

        // Re-running adds nothing and never touches a module the admin has published meanwhile.
        $published = $this->publishVersion($this->version($modules[0], 1));
        $this->seed(DatabaseSeeder::class);
        $this->seed(ConsentDemoTemplateSeeder::class);
        $this->assertSame(14, DentalSpecialty::query()->count());
        $this->assertSame(90, Procedure::query()->count());
        $this->assertSame(27, ConsentTemplate::query()->count());
        $this->assertSame(1, $modules[0]->versions()->count());
        $this->assertSame('published', $published->refresh()->status->value);
    }

    public function test_the_demo_seeder_refuses_production(): void
    {
        $this->app['env'] = 'production';
        $this->expectExceptionMessage('must not run in production');
        app(ConsentDemoTemplateSeeder::class)->run($this->importer());
    }
}
