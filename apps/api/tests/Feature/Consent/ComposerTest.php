<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Composition\Composer;
use App\Modules\Consent\Composition\Composition;
use App\Modules\Consent\Composition\CompositionInput;
use App\Modules\Consent\Composition\ProcedureSelection;
use App\Modules\Consent\Enums\ConsentKind;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Library\TemplateLibrary;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\Procedure;
use App\Support\Api\ApiException;
use Database\Seeders\ConsentDemoTemplateSeeder;
use Illuminate\Validation\ValidationException;
use Tests\TestCase;

/** docs/dental-consent-api.md §8, composer rules 1–7: one test per rule. */
class ComposerTest extends TestCase
{
    use CompositionFixtures;

    protected function setUp(): void
    {
        parent::setUp();
        $this->modules();
    }

    /** @param list<Procedure> $procedures */
    private function compose(array $procedures, bool $la = false, bool $rad = false, bool $minor = false, bool $demo = false, ConsentKind $kind = ConsentKind::Treatment, array $placeholders = [], ?string $generalTemplateId = null): Composition
    {
        $selections = array_map(fn (Procedure $p, int $i) => new ProcedureSelection($p->id, $placeholders[$i] ?? []), $procedures, array_keys($procedures));

        return app(Composer::class)->compose(new CompositionInput($kind, $selections, $la, $rad, $minor, $demo, $generalTemplateId));
    }

    /** @return list<string> */
    private function column(Composition $c, string $field): array
    {
        return array_map(fn (array $b) => $b[$field], $c->blocks);
    }

    /** @return list<string> */
    private function texts(Composition $c): array
    {
        return $this->column($c, 'body_en');
    }

    public function test_rule_1_specific_risks_of_two_procedures_are_both_kept_even_with_the_same_wording(): void
    {
        $same = 'تورم مؤقت بعد العلاج';
        $a = $this->procedureWithTemplate([[SectionType::Risks, SectionCondition::Always, null, $same]]);
        $b = $this->procedureWithTemplate([[SectionType::Risks, SectionCondition::Always, null, $same]]);

        $c = $this->compose([$a, $b]);

        $this->assertSame(["Text {$same}", "Text {$same}"], $this->texts($c));
        $this->assertSame(['p1.s1', 'p2.s1'], $this->column($c, 'key'));
        $this->assertSame([1, 2], $this->column($c, 'procedure_index'));
        $this->assertSame(['procedure', 'procedure'], $this->column($c, 'group'));
    }

    public function test_rule_4_general_statements_are_deduplicated_only_by_dedupe_key_and_the_first_wins(): void
    {
        $a = $this->procedureWithTemplate([
            [SectionType::General, SectionCondition::Always, 'general.photos', 'first wording'],
            [SectionType::General, SectionCondition::Always, null, 'no key'],
        ]);
        $b = $this->procedureWithTemplate([
            [SectionType::General, SectionCondition::Always, 'general.photos', 'second wording'],  // same key: dropped
            [SectionType::General, SectionCondition::Always, 'general.other', 'first wording'],    // same text, other key: kept
            [SectionType::General, SectionCondition::Always, null, 'no key'],                      // no key: never merged
        ]);

        $c = $this->compose([$a, $b]);

        $this->assertSame(['Text first wording', 'Text no key', 'Text first wording', 'Text no key'], $this->texts($c));
        $this->assertSame(['p1.s1', 'p1.s2', 'p2.s2', 'p2.s3'], $this->column($c, 'key'));
        $this->assertSame(['general', 'general', 'general', 'general'], $this->column($c, 'group'));
    }

    public function test_rule_2_conditional_sections_are_dropped_when_the_answer_is_no(): void
    {
        $p = $this->procedureWithTemplate([
            [SectionType::Description, SectionCondition::Always, null, 'always'],
            [SectionType::LocalAnaesthesia, SectionCondition::LocalAnaesthesia, null, 'la note'],
            [SectionType::Radiography, SectionCondition::Radiography, null, 'xray note'],
            [SectionType::Risks, SectionCondition::Minor, null, 'minor note'],
        ]);

        $this->assertSame(['Text always'], $this->texts($this->compose([$p])));

        $all = $this->compose([$p], la: true, rad: true, minor: true);
        $own = array_values(array_filter($all->blocks, fn (array $b) => $b['group'] === 'procedure'));
        $this->assertSame(['Text always', 'Text la note', 'Text xray note', 'Text minor note'], array_column($own, 'body_en'));
    }

    public function test_rule_3_the_la_and_radiography_modules_appear_exactly_once(): void
    {
        $a = $this->procedureWithTemplate();
        $b = $this->procedureWithTemplate();

        $c = $this->compose([$a, $b], la: true, rad: true);
        $keys = $this->column($c, 'key');
        $this->assertSame(['m.la.s1', 'm.la.s2'], array_values(array_filter($keys, fn ($k) => str_starts_with($k, 'm.la'))));
        $this->assertSame(['m.rad.s1', 'm.rad.s2'], array_values(array_filter($keys, fn ($k) => str_starts_with($k, 'm.rad'))));
        $this->assertSame(4, count(array_filter($c->blocks, fn (array $b) => $b['group'] === 'module')));

        $none = $this->compose([$a, $b]);
        $this->assertSame([], array_filter($none->blocks, fn (array $b) => $b['group'] === 'module'));
        $laOnly = $this->compose([$a], la: true);
        $this->assertSame(['m.la.s1', 'm.la.s2'], array_values(array_filter($this->column($laOnly, 'key'), fn ($k) => str_starts_with($k, 'm.'))));
    }

    public function test_rule_6_ga_never_enters_the_treatment_record_and_the_treatment_never_enters_ga(): void
    {
        $p = $this->procedureWithTemplate([[SectionType::Risks, SectionCondition::Always, null, 'treatment risk']]);
        $ga = $this->templateWith(TemplateKind::Ga, [
            [SectionType::Risks, SectionCondition::Always, null, 'ga risk'],
            [SectionType::PatientAck, SectionCondition::Always, 'general.patient_ack'],
        ]);

        $treatment = $this->compose([$p], la: true, rad: true);
        $this->assertNotContains($ga->id, array_column(array_column($treatment->blocks, 'source'), 'template_id'));
        $this->assertNotContains('Text ga risk', $this->texts($treatment));

        $gaRecord = $this->compose([$p], la: true, rad: true, kind: ConsentKind::Ga);
        $this->assertSame([$ga->id], array_values(array_unique(array_column(array_column($gaRecord->blocks, 'source'), 'template_id'))));
        $this->assertSame(['Text ga risk', "Text {$ga->code}#2"], $this->texts($gaRecord));
        $this->assertSame(['g.s1', 'g.s2'], $this->column($gaRecord, 'key'));
        $this->assertSame([], $gaRecord->procedureVersions);
    }

    public function test_rule_5_guardian_sections_only_for_a_minor(): void
    {
        $p = $this->procedureWithTemplate([
            [SectionType::Description],
            [SectionType::Guardian, SectionCondition::Always],   // even with condition always
            [SectionType::Guardian, SectionCondition::Minor],
        ]);

        $this->assertSame(['description'], $this->column($this->compose([$p]), 'section_type'));
        $this->assertSame(['description', 'guardian', 'guardian'], $this->column($this->compose([$p], minor: true), 'section_type'));
    }

    public function test_rule_5_the_order_of_blocks(): void
    {
        $a = $this->procedureWithTemplate([
            [SectionType::Guardian, SectionCondition::Minor],
            [SectionType::DoctorAck],
            [SectionType::PatientAck, SectionCondition::Always, 'general.patient_ack'],
            [SectionType::General, SectionCondition::Always, 'general.photos'],
            [SectionType::PatientQuestions],
            [SectionType::Risks],
            [SectionType::Description],
        ]);
        $b = $this->procedureWithTemplate([
            [SectionType::PatientAck, SectionCondition::Always, 'general.patient_ack'],
            [SectionType::Risks, SectionCondition::Always, 'general.infection'],   // a dedupe key makes it general
            [SectionType::Benefits],
        ]);

        $c = $this->compose([$a, $b], la: true, rad: true, minor: true);

        $this->assertSame([
            'p1.s6', 'p1.s7',          // procedure 1, its own order
            'p2.s3',                   // procedure 2
            'm.la.s1', 'm.la.s2',      // LA module
            'm.rad.s1', 'm.rad.s2',    // radiography module
            'p1.s4', 'p2.s2',          // general statements, procedure order
            'p1.s5',                   // patient_questions
            'p1.s3',                   // patient_ack (procedure 2's copy dropped by its key)
            'p1.s2',                   // doctor_ack
            'p1.s1',                   // guardian
        ], $this->column($c, 'key'));
    }

    public function test_placeholders_are_filled_per_procedure_and_left_as_written_when_not_given(): void
    {
        $a = $this->procedureWithTemplate([[SectionType::Description, SectionCondition::Always, null, 'السن {{ tooth }} المنطقة {{area}}']]);
        $b = $this->procedureWithTemplate([[SectionType::Description, SectionCondition::Always, null, 'السن {{tooth}}']]);

        $c = $this->compose([$a, $b], placeholders: [['tooth' => '36', 'area' => null], []]);

        $this->assertSame(['نص السن 36 المنطقة {{area}}', 'نص السن {{tooth}}'], $this->column($c, 'body_ar'));
        $this->assertSame(['Text السن 36 المنطقة {{area}}', 'Text السن {{tooth}}'], $this->texts($c));
    }

    public function test_rule_1_a_template_without_a_published_version_is_refused_with_the_procedure(): void
    {
        $published = $this->procedureWithTemplate();
        $draftOnly = $this->procedureWithTemplate(publish: false);

        try {
            $this->compose([$published, $draftOnly]);
            $this->fail('A draft template was composed for a normal clinic.');
        } catch (ApiException $e) {
            $this->assertSame(422, $e->status);
            $this->assertSame('template_not_published', $e->errorCode);
            $this->assertSame(['procedure_id' => $draftOnly->id], $e->details);
        }
    }

    public function test_a_demo_clinic_uses_drafts_and_watermarks_them(): void
    {
        $draftOnly = $this->procedureWithTemplate([[SectionType::Description, SectionCondition::Always, null, 'draft text']], publish: false);
        $published = $this->procedureWithTemplate();

        $c = $this->compose([$draftOnly], demo: true);
        $this->assertSame('draft', $c->watermark);
        $this->assertSame(['Text draft text'], $this->texts($c));
        $this->assertTrue($c->procedureVersions[1]->isDraft());

        $this->assertNull($this->compose([$published], demo: true)->watermark);
        $this->assertNull($this->compose([$published], la: true, rad: true)->watermark);
    }

    public function test_a_demo_clinic_still_prefers_the_published_version(): void
    {
        $p = $this->procedureWithTemplate([[SectionType::Description, SectionCondition::Always, null, 'v1']]);
        $template = ConsentTemplate::query()->where('procedure_id', $p->id)->firstOrFail();
        $draft = app(TemplateLibrary::class)->newVersion($template);
        app(TemplateLibrary::class)->replaceSections($draft, [$this->sec([SectionType::Description, SectionCondition::Always, null, 'v2'], 'x')]);

        $c = $this->compose([$p], demo: true);

        $this->assertSame(['Text v1'], $this->texts($c));
        $this->assertNull($c->watermark);
    }

    public function test_draft_modules_are_refused_for_a_normal_clinic_and_watermarked_for_a_demo_one(): void
    {
        $this->modulesAsDrafts();
        $p = $this->procedureWithTemplate();

        try {
            $this->compose([$p], la: true);
            $this->fail('A draft module was composed for a normal clinic.');
        } catch (ApiException $e) {
            $this->assertSame('template_not_published', $e->errorCode);
            $this->assertSame(['template_code' => 'MOD-LA-GENERAL'], $e->details);
        }
        $this->assertSame('draft', $this->compose([$p], la: true, demo: true)->watermark);
    }

    public function test_a_retired_template_is_not_selectable(): void
    {
        $p = $this->procedureWithTemplate();
        app(TemplateLibrary::class)->retire(ConsentTemplate::query()->where('procedure_id', $p->id)->firstOrFail());

        try {
            $this->compose([$p], demo: true);
            $this->fail('A retired template was composed.');
        } catch (ValidationException $e) {
            $this->assertArrayHasKey('procedures.0.procedure_id', $e->errors());
        }

        $general = $this->templateWith(TemplateKind::General, [[SectionType::Description]]);
        app(TemplateLibrary::class)->retire($general);
        $this->expectException(ValidationException::class);
        $this->compose([], kind: ConsentKind::General, generalTemplateId: $general->id);
    }

    public function test_an_inactive_procedure_is_not_selectable(): void
    {
        $p = $this->procedureWithTemplate();
        $p->update(['active' => false]);

        $this->expectException(ValidationException::class);
        $this->compose([$p]);
    }

    public function test_a_general_record_takes_its_template_then_the_modules_then_the_closing(): void
    {
        $general = $this->templateWith(TemplateKind::General, [
            [SectionType::PatientAck, SectionCondition::Always, 'general.patient_ack'],
            [SectionType::Description],
            [SectionType::LocalAnaesthesia, SectionCondition::LocalAnaesthesia],
        ]);

        $c = $this->compose([], la: true, kind: ConsentKind::General, generalTemplateId: $general->id);

        $this->assertSame(['g.s2', 'g.s3', 'm.la.s1', 'm.la.s2', 'g.s1'], $this->column($c, 'key'));
        $this->assertSame($general->id, $c->main?->template->id);

        $procedureTemplate = ConsentTemplate::query()->where('procedure_id', $this->procedureWithTemplate()->id)->firstOrFail();
        $this->expectException(ValidationException::class);
        $this->compose([], kind: ConsentKind::General, generalTemplateId: $procedureTemplate->id);
    }

    public function test_rule_6_the_ga_template_of_the_procedure_specialty_wins_over_the_general_one(): void
    {
        $endo = $this->procedureWithTemplate(specialty: 'endodontics');
        $surgery = $this->procedureWithTemplate(specialty: 'oral_surgery');
        $general = $this->templateWith(TemplateKind::Ga, [[SectionType::Description, SectionCondition::Always, null, 'general ga']]);
        $forSurgery = $this->templateWith(TemplateKind::Ga, [[SectionType::Description, SectionCondition::Always, null, 'surgery ga']], specialty: $this->specialty('oral_surgery'));

        $this->assertSame($forSurgery->id, $this->compose([$endo, $surgery], kind: ConsentKind::Ga)->main?->template->id);
        $this->assertSame($general->id, $this->compose([$endo], kind: ConsentKind::Ga)->main?->template->id);
    }

    public function test_rule_6_a_demo_clinic_with_only_the_demo_ga_template_uses_it(): void
    {
        $this->seed(ConsentDemoTemplateSeeder::class);
        $procedure = Procedure::query()->where('code', 'ENDO-RCT')->firstOrFail();

        $c = $this->compose([$procedure], minor: true, demo: true, kind: ConsentKind::Ga);

        $this->assertSame('DEMO-GA', $c->main?->template->code);
        $this->assertSame('draft', $c->watermark);
        $this->assertContains('guardian', $this->column($c, 'section_type'));

        $this->expectException(ApiException::class);
        $this->compose([$procedure], kind: ConsentKind::Ga);
    }

    private function modulesAsDrafts(): void
    {
        foreach (['MOD-LA-GENERAL', 'MOD-RAD-GENERAL'] as $code) {
            ConsentTemplate::query()->where('code', $code)->update(['code' => $code.'-OLD']);
        }
        $this->modules(publish: false);
    }
}
