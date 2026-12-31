<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Library\Import\TemplateImporter;
use App\Modules\Consent\Library\SectionData;
use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\TemplateSection;
use App\Modules\Consent\Models\TemplateVersion;
use App\Modules\Consent\Records\DocumentHash;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

/**
 * Form fields on a general consent: `@field` in a `kind: general` template file, top-level `fields` of
 * `POST /dc/consents` and of a correction, `header.fields` of the document (docs/dental-consent-api.md §8, §12.3;
 * docs/dental-consent-template-format.md). Synthetic.
 */
class GeneralConsentFieldsTest extends TestCase
{
    use ConsentRecordFixtures;

    private ConsentTemplate $general;

    /** @return list<array<string, mixed>> */
    private static function definitions(): array
    {
        $o = fn (string $key, string $ar, string $en): array => ['key' => $key, 'label_ar' => $ar, 'label_en' => $en];

        return [
            ['key' => 'uses', 'type' => 'checkboxes', 'label_ar' => 'الاستخدامات المسموح بها', 'label_en' => 'Permitted uses', 'required' => true, 'other' => false,
                'options' => [$o('record', 'الملف الطبي فقط', 'Medical record only'), $o('education', 'التعليم دون إظهار الهوية', 'Education without identification')]],
            ['key' => 'note', 'type' => 'text', 'label_ar' => 'ملاحظة', 'label_en' => 'Note', 'required' => false, 'other' => false, 'options' => []],
        ];
    }

    protected function setUp(): void
    {
        parent::setUp();
        $this->setUpConsentWorld();
        $this->general = $this->templateWith(TemplateKind::General, [[SectionType::Description], [SectionType::PatientAck]], code: 'TEST-GEN-PHOTO');
        $this->publishGeneralFields(self::definitions());
    }

    /** A new published version of the general template, same sections, with [fields]. */
    private function publishGeneralFields(array $fields): TemplateVersion
    {
        $library = app(TemplateLibrary::class);
        $draft = $library->newVersion($this->general);
        $sections = TemplateSection::query()->where('version_id', $draft->id)->orderBy('ordinal')->get()
            ->map(fn (TemplateSection $s) => SectionData::fromModel($s))->values()->all();
        $library->replaceSections($draft, $sections, null, $fields);

        return $this->publishVersion($draft->refresh());
    }

    /** @param array<string, mixed> $overrides */
    private function general(array $overrides = []): array
    {
        return ['kind' => 'general', 'general_template_id' => $this->general->id, 'procedures' => null, 'local_anaesthesia' => false, ...$overrides];
    }

    public function test_a_general_template_file_may_declare_fields_other_kinds_still_may_not(): void
    {
        $file = fn (string $kind): string => "@template\ncode: TEST-GEN-FIELDS\nkind: {$kind}\ntitle_ar: نموذج تجريبي\ntitle_en: Test template\n\n"
            ."@field\nkey: uses\ntype: checkboxes\nlabel_ar: الاستخدامات\nlabel_en: Uses\nrequired: yes\noption: record | الملف الطبي | Medical record\n\n"
            ."@section\ntype: description\n[ar]\nنص تجريبي.\n[en]\nSynthetic text.\n";
        $importer = app(TemplateImporter::class);

        $report = $importer->import($file('general'));
        $this->assertSame([], $report->errors);
        $this->assertSame(['uses'], array_column(TemplateVersion::query()->findOrFail($report->versionId)->fields, 'key'));

        $errors = $importer->validate(str_replace('TEST-GEN-FIELDS', 'TEST-GA-FIELDS', $file('ga')))->errors;
        $this->assertSame([[7, '@field للنماذج من النوع procedure أو general فقط: يملؤه الطبيب لكل إجراء أو للإقرار العام.']], array_map(fn (array $e): array => [$e['line'], $e['message']], $errors));
    }

    public function test_the_library_list_carries_a_general_templates_fields(): void
    {
        $row = collect($this->getJson('/api/v1/dc/templates?kind=general', $this->headers())->assertOk()->json('data'))->firstWhere('id', $this->general->id);
        $this->assertSame(self::definitions(), $row['fields']);
        $this->assertSame(self::definitions(), $this->getJson("/api/v1/dc/templates/{$this->general->id}", $this->headers())->assertOk()->json('data.version.fields'));
    }

    public function test_answers_are_stored_shown_and_resolved_into_the_header(): void
    {
        $data = $this->createConsent($this->general(['fields' => ['uses' => ['education', 'record', 'education'], 'note' => '  Case 12-B ']]))
            ->assertCreated()->json('data');

        $record = ConsentRecord::query()->findOrFail($data['id']);
        $this->assertEquals(['uses' => ['options' => ['record', 'education'], 'other' => null], 'note' => 'Case 12-B'], $record->fields);
        $this->assertSame(TemplateVersion::query()->where('template_id', $this->general->id)->where('version_no', 2)->value('id'), $record->general_template_version_id);
        // The Consent shape: the template, the answers as stored and the definitions, for a correction.
        $this->assertSame(['id' => $this->general->id, 'code' => 'TEST-GEN-PHOTO', 'title_ar' => 'نموذج TEST-GEN-PHOTO', 'title_en' => 'Template TEST-GEN-PHOTO'], $data['general_template']);
        $this->assertEquals(['uses' => ['options' => ['record', 'education'], 'other' => null], 'note' => 'Case 12-B'], $data['fields']);
        $this->assertSame(self::definitions(), $data['template_fields']);

        $document = $this->postJson("/api/v1/dc/consents/{$data['id']}/preview", [], $this->headers())->assertOk()->json('data');
        $fields = $document['header']['fields'];
        $this->assertSame(['key', 'type', 'label_ar', 'label_en', 'options', 'other', 'text'], array_keys($fields[0]));
        $this->assertSame([true, true], array_column($fields[0]['options'], 'checked'));
        $this->assertSame([[], null, 'Case 12-B'], [$fields[1]['options'], $fields[1]['other'], $fields[1]['text']]);
        $this->assertSame([], $document['header']['procedures']);
        // Part of the hashed document like the rest of the header.
        $this->assertNotSame(DocumentHash::of($document), DocumentHash::of(['header' => [...$document['header'], 'fields' => []]] + $document));
    }

    public function test_other_records_have_no_fields(): void
    {
        $treatment = $this->createConsent()->assertCreated()->json('data');
        $this->assertSame([null, [], []], [$treatment['general_template'], $treatment['fields'], $treatment['template_fields']]);
        $this->assertSame('{}', (string) DB::table('consent_records')->where('id', $treatment['id'])->value('fields'));
        $this->assertSame([], $this->postJson("/api/v1/dc/consents/{$treatment['id']}/preview", [], $this->headers())->assertOk()->json('data.header.fields'));

        // A general template without fields: nothing to answer, nothing in the header.
        $plain = $this->templateWith(TemplateKind::General, [[SectionType::Description]]);
        $id = $this->createConsent($this->general(['general_template_id' => $plain->id]))->assertCreated()->json('data.id');
        $this->assertSame([], $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertOk()->json('data.header.fields'));
    }

    public function test_answers_are_checked_against_the_general_template(): void
    {
        $codes = fn (array $body): array => $this->createConsent($body)->assertUnprocessable()->json('error.details.codes') ?? [];

        $this->assertSame(['fields.uses' => ['field_required']], $codes($this->general()));
        $this->assertSame(['fields.uses' => ['field_required']], $codes($this->general(['fields' => ['note' => 'x']])));
        $this->assertSame(['fields.colour' => ['unknown_field']], $codes($this->general(['fields' => ['uses' => ['record'], 'colour' => 'red']])));
        $this->assertSame(['fields.uses.options.0' => ['unknown_option']], $codes($this->general(['fields' => ['uses' => ['face']]])));
        $this->assertSame(['fields.uses.other' => ['other_not_allowed']], $codes($this->general(['fields' => ['uses' => ['other' => 'نص']]])));
        $this->assertSame(['fields' => ['fields_invalid']], $codes($this->general(['fields' => ['record']])));
        // Only with a general consent; a treatment's fields go under its procedures.
        $this->createConsent(['fields' => ['uses' => ['record']]])->assertUnprocessable()->assertJsonStructure(['error' => ['details' => ['fields' => ['fields']]]]);
        $this->assertSame(0, ConsentRecord::query()->count());
    }

    public function test_a_correction_carries_its_own_answers(): void
    {
        $parent = $this->createConsent($this->general(['fields' => ['uses' => ['record']]]))->assertCreated()->json('data.id');
        $consent = ConsentRecord::query()->findOrFail($parent);
        $this->signatory($consent);
        DB::table('consent_records')->where('id', $parent)->update($this->signedColumns($consent));

        $body = $this->body($this->general(['fields' => []]));
        unset($body['patient_id']);
        $this->assertSame(['fields.uses' => ['field_required']], $this->postJson("/api/v1/dc/consents/{$parent}/correction", $body, $this->headers())
            ->assertUnprocessable()->json('error.details.codes'));

        $body['fields'] = ['uses' => ['record', 'education']];
        $child = $this->postJson("/api/v1/dc/consents/{$parent}/correction", $body, $this->headers())->assertCreated()->json('data');
        $this->assertSame($parent, $child['supersedes_id']);
        $this->assertEquals(['uses' => ['options' => ['record', 'education'], 'other' => null]], $child['fields']);
    }
}
