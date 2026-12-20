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
        return array_merge(['stage' => 'statement', 'received_on' => now()->toDateString(), 'notes' => 'طلب المحقق إفادة ثانية بعد ورود تقرير اللجنة. للتواصل 0551234567.'], $overrides);
    }

    public function test_a_stage_is_added_after_the_previous_one_is_approved(): void
    {
        $id = $this->postJson("/api/v1/cases/{$this->root->id}/stages", $this->stage(['reference_no' => '7781/1448']))->assertCreated()
            ->assertJsonPath('data.code', $this->root->code.'-2')
            ->assertJsonPath('data.stage', 'statement')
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
        $this->getJson("/api/v1/cases/{$this->root->id}")->assertOk()->assertJsonPath('data.stages.1.id', $id)->assertJsonPath('data.stage', 'statement');
    }

    public function test_one_stage_at_a_time_and_only_with_a_template(): void
    {
        $this->postJson("/api/v1/cases/{$this->root->id}/stages", $this->stage(['stage' => 'appeal']))
            ->assertStatus(422)->assertJsonPath('error.code', 'stage_template_pending');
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
        $this->assertStringContainsString('المرحلة الحالية: إفادة', $facts);
        $this->assertStringContainsString('طلب المحقق إفادة ثانية', $facts);
        $this->assertSame(['خطاب الشكوى الأول.', 'محضر التحقيق.'], array_map(fn (array $d) => $d['pages'][0]['text'], CaseBundle::documents($stage)));
        // The first stage never sees what came after it.
        $this->assertCount(1, CaseBundle::documents($this->root));
        $this->assertSame('statement', $stage->responseType());
    }

    public function test_the_lawyer_on_a_later_stage_can_open_the_first_stage_documents(): void
    {
        $doc = $this->document($this->root, 'خطاب الشكوى الأول.');
        $stage = DentalCase::factory()->status(CaseStatus::LawyerReview)->create([
            'dentist_id' => $this->dentist->id, 'root_case_id' => $this->root->id, 'parent_case_id' => $this->root->id, 'stage' => 'statement',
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
        $this->putJson("/api/v1/cases/{$id}/outcome", ['outcome' => 'no_liability'])->assertOk()->assertJsonPath('data.outcome.value', 'no_liability');
        $this->assertSame('no_liability', $this->root->refresh()->outcome?->value);
        $this->assertNull(DentalCase::query()->findOrFail($id)->outcome);
    }
}
