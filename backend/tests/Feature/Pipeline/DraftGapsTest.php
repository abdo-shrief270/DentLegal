<?php

namespace Tests\Feature\Pipeline;

use App\Modules\Cases\Enums\CaseStatus;
use App\Modules\Cases\Models\DentalCase;
use App\Modules\Identity\Enums\ConsentType;
use App\Modules\Identity\Models\User;
use App\Modules\Pipeline\Models\Draft;
use App\Modules\Pipeline\Models\DraftVersion;
use Tests\TestCase;

/** The dentist fills the «(…)» gaps of the AI draft before sending it for review. Synthetic data only. */
class DraftGapsTest extends TestCase
{
    private User $dentist;

    private DentalCase $case;

    private Draft $draft;

    protected function setUp(): void
    {
        parent::setUp();
        $this->dentist = $this->actingAsDentist();
        $this->case = DentalCase::factory()->status(CaseStatus::AiReady)->create(['dentist_id' => $this->dentist->id]);
        $this->draft = Draft::query()->create(['case_id' => $this->case->id, 'status' => 'ai_generated', 'response_type' => 'statement']);
        $para = fn (string $text) => ['text' => $text, 'legal_claim' => false, 'citations' => [['ref' => 'D1', 'quote' => 'تنميل']]];
        $v1 = $this->draft->versions()->create(['version_no' => 1, 'author_type' => 'ai', 'content_json' => [
            'title' => 'الموضوع: إفادة الطبيب', 'addressee' => 'إلى سعادة الخبير الطبي المختص', 'salutation' => 'السلام عليكم', 'closing' => 'الطبيب: {{DENTIST_NAME}}',
            'attachments' => [], 'unsupported_points' => ['رقم السن', 'تاريخ المراجعة'],
            'intro' => $para('حضر [PATIENT] بتاريخ (…) إلى العيادة.'),
            'sections' => [
                ['kind' => 'facts', 'heading' => 'أولًا', 'paragraphs' => [$para('السن رقم (…): الإجراء العلاجي المقترح (...)، ومبرراته موثقة.')]],
                ['kind' => 'treatment', 'heading' => 'ثانيًا', 'paragraphs' => [$para('شُرحت الخطة للمريض.')]],
            ],
        ]]);
        $this->draft->update(['current_version_id' => $v1->id]);
    }

    public function test_the_draft_lists_its_gaps_with_their_context(): void
    {
        $this->getJson("/api/v1/cases/{$this->case->id}/draft")->assertOk()
            ->assertJsonPath('data.can_fill_gaps', true)
            ->assertJsonCount(3, 'data.gaps')
            ->assertJsonPath('data.gaps.0.field', 'intro')
            ->assertJsonPath('data.gaps.0.before', 'حضر المريض (الرمز '.$this->case->patient_code.') بتاريخ')
            ->assertJsonPath('data.gaps.1.field', 'sections.0.paragraphs.0')
            ->assertJsonPath('data.gaps.2.index', 1)
            ->assertJsonPath('data.gaps.2.after', '، ومبرراته موثقة.');
    }

    public function test_filling_saves_a_dentist_version_the_lawyer_starts_from(): void
    {
        $this->postJson("/api/v1/cases/{$this->case->id}/draft/gaps", ['fills' => [
            ['field' => 'intro', 'index' => 0, 'value' => ' 12/03/2026 '],
            ['field' => 'sections.0.paragraphs.0', 'index' => 1, 'value' => "حشوة تجميلية\nللمريض 0551234567"],
            ['field' => 'sections.0.paragraphs.0', 'index' => 0, 'value' => ''],
        ]])->assertOk()
            ->assertJsonPath('data.version.author', 'dentist')
            ->assertJsonPath('data.version.intro.text', 'حضر المريض (الرمز '.$this->case->patient_code.') بتاريخ 12/03/2026 إلى العيادة.')
            ->assertJsonPath('data.version.sections.0.paragraphs.0.text', 'السن رقم (…): الإجراء العلاجي المقترح حشوة تجميلية للمريض [PHONE_1]، ومبرراته موثقة.')
            ->assertJsonPath('data.version.sections.0.paragraphs.0.citations.0.ref', 'D1')
            ->assertJsonCount(1, 'data.gaps');

        $draft = $this->draft->refresh();
        $current = DraftVersion::query()->findOrFail($draft->current_version_id);
        $this->assertSame(2, $current->version_no);
        $this->assertSame($this->dentist->id, $current->author_id);
        // The placeholders stay in the stored text; only the display fills them.
        $this->assertSame('الطبيب: {{DENTIST_NAME}}', $current->content_json['closing']);
    }

    public function test_gaps_can_only_be_filled_before_review_and_must_exist(): void
    {
        $this->postJson("/api/v1/cases/{$this->case->id}/draft/gaps", ['fills' => [['field' => 'intro', 'index' => 3, 'value' => 'x']]])
            ->assertUnprocessable()->assertJsonPath('error.details.codes', ['fills.0' => ['gap_not_found']]);
        $this->postJson("/api/v1/cases/{$this->case->id}/draft/gaps", ['fills' => [['field' => 'closing', 'index' => 0, 'value' => 'x']]])->assertUnprocessable();

        foreach ([ConsentType::LawyerAccess] as $type) {
            $this->dentist->consents()->create(['type' => $type, 'version' => config('dentlegal.consent_versions.'.$type->value), 'granted_at' => now()]);
        }
        $this->postJson("/api/v1/cases/{$this->case->id}/submit-review")->assertOk();
        $this->getJson("/api/v1/cases/{$this->case->id}/draft")->assertJsonPath('data.can_fill_gaps', false);
        $this->postJson("/api/v1/cases/{$this->case->id}/draft/gaps", ['fills' => [['field' => 'intro', 'index' => 0, 'value' => 'x']]])->assertConflict();

        $other = DentalCase::factory()->status(CaseStatus::AiReady)->create();
        $this->postJson("/api/v1/cases/{$other->id}/draft/gaps", ['fills' => [['field' => 'intro', 'index' => 0, 'value' => 'x']]])->assertNotFound();
    }
}
