<?php

namespace Tests\Feature\Cases;

use App\Modules\Cases\Enums\CaseStatus;
use App\Modules\Cases\Models\DentalCase;
use App\Modules\Documents\Models\Document;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use App\Modules\Pipeline\Models\Draft;
use App\Modules\Pipeline\Support\CaseBundle;
use Tests\TestCase;

/** Procedural stages within one case, and the final outcome. Synthetic cases only. */
class CaseStagesTest extends TestCase
{
    private User $dentist;

    private DentalCase $root;

    protected function setUp(): void
    {
        parent::setUp();
        $this->dentist = $this->actingAsDentist();
        $this->root = DentalCase::factory()->status(CaseStatus::Approved)->create(['dentist_id' => $this->dentist->id, 'approved_at' => now()->subDay()]);
    }

    private function document(DentalCase $case, string $text): Document
    {
        $doc = (new Document)->forceFill([
            'case_id' => $case->id, 'kind' => 'complaint_letter', 'original_name' => 'letter.pdf', 'mime' => 'application/pdf', 'size_bytes' => 100,
            'storage_key' => 'x', 'wrapped_key' => 'x', 'sha256' => str_repeat('0', 64), 'page_count' => 1, 'ocr_status' => 'done', 'ocr_confidence' => 0.9,
        ]);
        $doc->save();
        $doc->pages()->create(['page_no' => 1, 'text_masked' => $text, 'confidence' => 0.9, 'method' => 'ocr', 'masked_entity_counts' => []]);

        return $doc;
    }

    /** @return array<string, string> */
    private function stage(array $overrides = []): array
    {
        return array_merge([
            'stage' => 'investigation_statement', 'received_on' => now()->toDateString(), 'notes' => 'طلب المحقق إفادة ثانية بعد ورود تقرير اللجنة. للتواصل 0551234567.',
            'stage_data' => ['investigation_date' => now()->toDateString(), 'investigator_questions' => "هل شرحت المضاعفات؟\nهل وقّع المريض الإقرار؟", 'judgment_summary' => 'ليس لهذه المرحلة'],
        ], $overrides);
    }

    public function test_a_stage_is_added_after_the_previous_one_is_approved(): void
    {
        $id = $this->postJson("/api/v1/cases/{$this->root->id}/stages", $this->stage(['reference_no' => '7781/1448']))->assertCreated()
            ->assertJsonPath('data.code', $this->root->code.'-2')
            ->assertJsonPath('data.stage', 'investigation_statement')
            ->assertJsonPath('data.stage_group', 'statement')
            ->assertJsonPath('data.stage_data.investigation_date', now()->toDateString())
            ->assertJsonMissingPath('data.stage_data.judgment_summary')
            ->assertJsonPath('data.requirements.0.key', 'summons')
            ->assertJsonPath('data.actions.next_stages', ['settlement', 'court_memo', 'violation_objection'])
            ->assertJsonPath('data.status', 'draft')
            ->assertJsonPath('data.root_case_id', $this->root->id)
            ->assertJsonPath('data.complaint_no', '7781/1448')
            ->assertJsonPath('data.patient_code', $this->root->patient_code)
            ->assertJsonPath('data.stages.1.no', 2)
            ->assertJsonPath('data.actions.can_add_stage', false)
            ->json('data.id');

        $stage = DentalCase::query()->findOrFail($id);
        $this->assertSame($this->root->id, $stage->parent_case_id);
        $this->assertStringContainsString('[PHONE_1]', $stage->facts_masked);
        $this->assertStringNotContainsString('0551234567', $stage->facts_masked);

        // One card per case in the list, with its stages.
        $this->getJson('/api/v1/cases')->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $this->root->id)->assertJsonCount(2, 'data.0.stages')->assertJsonPath('data.0.stages.1.status', 'draft');
        // The first stage shows the whole chain too.
        $this->getJson("/api/v1/cases/{$this->root->id}")->assertOk()->assertJsonPath('data.stages.1.id', $id)->assertJsonPath('data.stage', 'report_statement');
    }

    public function test_one_stage_at_a_time_with_the_data_its_group_needs(): void
    {
        // An objection answers a judgment: its date and summary are required.
        $this->postJson("/api/v1/cases/{$this->root->id}/stages", $this->stage(['stage' => 'conviction_appeal']))
            ->assertUnprocessable()->assertJsonValidationErrors(['stage_data.judgment_date']);
        $this->postJson("/api/v1/cases/{$this->root->id}/stages", $this->stage(['stage' => 'nonsense']))->assertUnprocessable();
        $this->postJson("/api/v1/cases/{$this->root->id}/stages", $this->stage(['received_on' => $this->root->received_on->copy()->subDay()->toDateString()]))
            ->assertUnprocessable()->assertJsonPath('error.details.codes.received_on', ['after_previous_stage']);

        $this->postJson("/api/v1/cases/{$this->root->id}/stages", $this->stage())->assertCreated();
        // The new stage is not approved yet, from whichever stage the request comes.
        $this->postJson("/api/v1/cases/{$this->root->id}/stages", $this->stage())->assertConflict()->assertJsonPath('error.code', 'invalid_state');

        $open = DentalCase::factory()->status(CaseStatus::AiReady)->create(['dentist_id' => $this->dentist->id]);
        $this->postJson("/api/v1/cases/{$open->id}/stages", $this->stage())->assertConflict();
        $other = DentalCase::factory()->status(CaseStatus::Approved)->create();
        $this->postJson("/api/v1/cases/{$other->id}/stages", $this->stage())->assertNotFound();
    }

    public function test_a_later_stage_sends_the_whole_file_to_the_model(): void
    {
        $this->document($this->root, 'خطاب الشكوى الأول.');
        $id = $this->postJson("/api/v1/cases/{$this->root->id}/stages", $this->stage())->json('data.id');
        $stage = DentalCase::query()->findOrFail($id);
        $this->document($stage, 'محضر التحقيق.');

        $facts = CaseBundle::case($stage)['facts'];
        $this->assertStringStartsWith($this->root->facts_masked, $facts);
        $this->assertStringContainsString('المرحلة الحالية: إفادة محضر التحقيق', $facts);
        $this->assertStringContainsString("أسئلة المحقق:\nهل شرحت المضاعفات؟", $facts);
        $this->assertStringContainsString('طلب المحقق إفادة ثانية', $facts);
        $this->assertSame(['خطاب الشكوى الأول.', 'محضر التحقيق.'], array_map(fn (array $d) => $d['pages'][0]['text'], CaseBundle::documents($stage)));
        // The first stage never sees what came after it.
        $this->assertCount(1, CaseBundle::documents($this->root));
        $this->assertSame('investigation_statement', $stage->responseType());
    }

    public function test_the_lawyer_on_a_later_stage_can_open_the_first_stage_documents(): void
    {
        $doc = $this->document($this->root, 'خطاب الشكوى الأول.');
        $stage = DentalCase::factory()->status(CaseStatus::LawyerReview)->create([
            'dentist_id' => $this->dentist->id, 'root_case_id' => $this->root->id, 'parent_case_id' => $this->root->id, 'stage' => 'investigation_statement',
        ]);
        $lawyer = User::factory()->lawyer()->create();
        $lawyer->forceFill(['two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()])->save();
        Draft::query()->create(['case_id' => $stage->id, 'status' => 'in_review', 'reviewer_id' => $lawyer->id, 'claimed_at' => now()]);
        $outsider = DentalCase::factory()->status(CaseStatus::Approved)->create();
        $otherDoc = $this->document($outsider, 'قضية أخرى.');

        $this->app['auth']->forgetGuards();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/'])
            ->actingAs($lawyer, 'web')->withSession([DashboardAuthController::PASSED => time()]);
        $this->getJson("/api/v1/lawyer/documents/{$doc->id}/view-url")->assertOk();
        $this->getJson("/api/v1/lawyer/documents/{$otherDoc->id}/view-url")->assertNotFound();
    }

    public function test_the_outcome_closes_the_case_and_can_be_cleared(): void
    {
        $draft = DentalCase::factory()->create(['dentist_id' => $this->dentist->id]);
        $this->putJson("/api/v1/cases/{$draft->id}/outcome", ['outcome' => 'dismissed'])->assertConflict();
        $this->putJson("/api/v1/cases/{$this->root->id}/outcome", ['outcome' => 'won'])->assertUnprocessable();

        $this->putJson("/api/v1/cases/{$this->root->id}/outcome", ['outcome' => 'settled', 'note' => 'تمت التسوية في جلسة الصلح. هوية 1023456789'])->assertOk()
            ->assertJsonPath('data.outcome.value', 'settled')
            ->assertJsonPath('data.actions.can_add_stage', false);
        $this->assertStringNotContainsString('1023456789', (string) $this->root->refresh()->outcome_note);
        $this->postJson("/api/v1/cases/{$this->root->id}/stages", $this->stage())->assertConflict();

        $this->putJson("/api/v1/cases/{$this->root->id}/outcome", ['outcome' => null])->assertOk()->assertJsonPath('data.outcome', null)
            ->assertJsonPath('data.actions.can_add_stage', true);
        $id = $this->postJson("/api/v1/cases/{$this->root->id}/stages", $this->stage())->assertCreated()->json('data.id');

        // Recorded from a later stage, it belongs to the whole case.
        $this->putJson("/api/v1/cases/{$id}/outcome", ['outcome' => 'acquitted'])->assertOk()->assertJsonPath('data.outcome.value', 'acquitted');
        $this->assertSame('acquitted', $this->root->refresh()->outcome?->value);
        $this->assertNull(DentalCase::query()->findOrFail($id)->outcome);
    }

    /** @return array<string, mixed> */
    private function newCase(array $overrides = []): array
    {
        return array_merge([
            'case_type' => 'complaint', 'authority' => 'المحكمة العامة بجدة', 'complaint_no' => '4471/1448', 'received_on' => now()->subDays(3)->toDateString(),
            'title' => 'مطالبة بتعويض بعد خلع ضرس', 'procedure' => 'خلع الضرس 48', 'procedure_date' => now()->subMonths(2)->toDateString(),
            'patient_code' => 'P-0091', 'claim_type' => 'compensation', 'facts' => 'يطالب المريض بتعويض عن تنميل في الشفة بعد الخلع، ويرى أن الطبيب لم يشرح المضاعفات.',
        ], $overrides);
    }

    public function test_a_case_starts_at_the_stage_the_dentist_picks(): void
    {
        $id = $this->postJson('/api/v1/cases', $this->newCase([
            'stage' => 'conviction_appeal',
            'stage_data' => ['judgment_date' => now()->subDays(5)->toDateString(), 'judgment_summary' => 'إلزام الطبيب بتعويض المريض. هوية 1023456789', 'objection_grounds' => 'لم يُستمع إلى الخبير.'],
        ]))->assertCreated()
            ->assertJsonPath('data.stage', 'conviction_appeal')->assertJsonPath('data.stage_group', 'court')
            ->assertJsonPath('data.requirements.0.key', 'judgment')
            ->assertJsonPath('data.stages.0.stage', 'conviction_appeal')
            ->json('data.id');
        $case = DentalCase::query()->findOrFail($id);
        $this->assertSame('conviction_appeal', $case->responseType());
        $this->assertStringNotContainsString('1023456789', (string) ($case->stage_data['judgment_summary'] ?? ''));
        $facts = CaseBundle::case($case)['facts'];
        $this->assertStringContainsString('المرحلة الحالية: الاعتراض على الإدانة', $facts);
        $this->assertStringContainsString('أسباب الاعتراض كما يراها الطبيب: لم يُستمع إلى الخبير.', $facts);

        $this->postJson('/api/v1/cases', $this->newCase(['stage' => 'conviction_appeal']))->assertUnprocessable()->assertJsonValidationErrors(['stage_data.judgment_summary']);
        // Older app builds send no stage: the report statement, as before.
        $this->postJson('/api/v1/cases', $this->newCase())->assertCreated()->assertJsonPath('data.stage', 'report_statement');
    }

    public function test_a_settlement_is_guidance_only_and_free(): void
    {
        $id = $this->postJson('/api/v1/cases', $this->newCase(['stage' => 'settlement', 'authority' => null, 'complaint_no' => null]))->assertCreated()
            ->assertJsonPath('data.stage_group', 'settlement')
            ->assertJsonPath('data.requirements', [])
            ->assertJsonPath('data.actions.can_upload_documents', false)
            ->assertJsonPath('data.actions.next_statuses', [])
            ->assertJsonPath('data.actions.can_add_stage', true)
            ->assertJsonPath('data.actions.next_stages', ['court_memo'])
            ->assertJsonPath('data.actions.outcome_options.0', 'settled')
            ->json('data.id');
        $this->postJson("/api/v1/cases/{$id}/analysis")->assertStatus(422)->assertJsonPath('error.code', 'stage_guidance_only');

        // No settlement: on to court, without a lawyer's approval in between.
        $this->postJson("/api/v1/cases/{$id}/stages", ['stage' => 'court_memo', 'received_on' => now()->toDateString(), 'authority' => 'المحكمة العامة بجدة', 'reference_no' => '5512/1448'])
            ->assertCreated()->assertJsonPath('data.authority', 'المحكمة العامة بجدة')->assertJsonPath('data.complaint_no', '5512/1448');

        // A settlement added later needs no date; the case can then close with it.
        $this->postJson("/api/v1/cases/{$this->root->id}/stages", ['stage' => 'settlement'])->assertCreated()->assertJsonPath('data.received_on', now()->toDateString());
        $this->putJson("/api/v1/cases/{$this->root->id}/outcome", ['outcome' => 'settled'])->assertOk();

        $fresh = DentalCase::query()->findOrFail($this->postJson('/api/v1/cases', $this->newCase(['stage' => 'settlement']))->json('data.id'));
        $this->putJson("/api/v1/cases/{$fresh->id}/outcome", ['outcome' => 'settled'])->assertOk()->assertJsonPath('data.outcome.value', 'settled');
    }
}
