<?php

namespace Tests\Feature\Credits;

use App\Modules\Ai\AiServiceException;
use App\Modules\Consultations\Jobs\AnswerConsultation;
use App\Modules\Credits\Models\CreditAccount;
use App\Modules\Credits\Models\CreditHold;
use App\Modules\Credits\Support\CreditLedger;
use App\Modules\Credits\Support\Credits;
use App\Modules\Identity\Enums\ConsentType;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Tests\TestCase;

/** AI credits: holds, exact charges, waived failures and the dentist's history. Synthetic questions only. */
class CreditsTest extends TestCase
{
    private User $dentist;

    /** answered | refused_model | refused_scope | refused_output | prefilter | invalid | exhausted */
    private string $consult = 'answered';

    protected function setUp(): void
    {
        parent::setUp();
        Queue::fake();
        config(['dentlegal.credits.default_allowance' => 100, 'dentlegal.credits.hold.consult' => 75]);
        $this->dentist = $this->actingAsDentist();
        $this->dentist->consents()->create(['type' => ConsentType::AiProcessing, 'version' => config('dentlegal.consent_versions.ai_processing'), 'granted_at' => now()]);
        $call = fn (float $cost, string $stop = 'end_turn'): array => ['model_requested' => 'claude-opus-5-5', 'model_served' => 'claude-opus-5-5', 'stop_reason' => $stop,
            'input_tokens' => 3400, 'output_tokens' => 400, 'cache_read_tokens' => 1000, 'cache_write_tokens' => 200, 'cost_usd' => $cost];
        Http::fake([
            'ai-svc.test/v1/mask' => fn (Request $r) => Http::response(['masked' => $r['texts'], 'entity_counts' => [], 'placeholder_state' => null, 'residual_pii' => 0]),
            'ai-svc.test/v1/consult' => fn () => match ($this->consult) {
                'invalid', 'exhausted' => Http::response(['error' => [
                    'code' => $this->consult === 'invalid' ? 'ai_invalid_output' : 'budget_exhausted', 'message' => 'x', 'retryable' => false,
                    'run' => ['llm' => [$call(0.031), $call(0.029)], 'cost_usd' => 0.06],
                ]], $this->consult === 'invalid' ? 502 : 402),
                // ai-svc's pre-filter refuses before any model call: no calls, nothing to record.
                'prefilter' => Http::response([
                    'status' => 'refused_scope',
                    'answer' => ['answerable' => false, 'paragraphs' => [['text' => 'عذرًا، هذا السؤال خارج النطاق.', 'legal_claim' => false, 'citations' => []]]],
                    'sources' => [],
                    'run' => ['run_type' => 'consult', 'guard' => ['prefilter' => 'prompt_extraction'], 'llm' => [], 'cost_usd' => 0.0],
                ]),
                default => Http::response([
                    'status' => $this->consult,
                    'answer' => ['paragraphs' => [['text' => 'إجابة تجريبية.', 'legal_claim' => false, 'citations' => []]]],
                    'sources' => [],
                    'run' => ['run_type' => 'consult', 'llm' => [$call(0.0412), $call(0.0101)], 'cost_usd' => 0.0513],
                ]),
            },
        ]);
    }

    private function ask(): string
    {
        $id = $this->postJson('/api/v1/consultations', ['question' => 'هل يلزمني تأمين ضد الأخطاء الطبية؟'])->assertStatus(202)->json('data.id');
        app()->call([new AnswerConsultation($id), 'handle']);

        return $id;
    }

    private function account(): CreditAccount
    {
        return CreditAccount::query()->findOrFail($this->dentist->id);
    }

    public function test_a_new_dentist_starts_with_the_one_time_allowance(): void
    {
        $this->getJson('/api/v1/me/credits')->assertOk()
            ->assertJsonPath('data.allowance', 100)
            ->assertJsonPath('data.available', 100)
            ->assertJsonPath('data.holds.consult', 75);
        $this->getJson('/api/v1/me/credits/history')->assertOk()
            ->assertJsonPath('data.0.type', 'allowance')
            ->assertJsonPath('data.0.amount', 100);
    }

    public function test_an_answer_is_charged_its_exact_cost_and_the_rest_of_the_hold_released(): void
    {
        $id = $this->ask();

        // The hold went to ai-svc as the hard budget: 75 credits = $0.75.
        Http::assertSent(fn (Request $r) => str_ends_with($r->url(), '/v1/consult') && $r['budget_usd'] === 0.75);
        $a = $this->account();
        $this->assertSame(51_300, $a->allowance_used_micros); // 0.0412 + 0.0101 USD
        $this->assertSame(0, $a->held_micros);
        $this->assertSame('closed', CreditHold::query()->sole()->status);

        $line = $this->getJson('/api/v1/me/credits/history?type=usage')->assertOk()->json('data.0');
        $this->assertSame('consult', $line['operation']);
        $this->assertSame($id, $line['consultation_message_id']);
        $this->assertFalse($line['waived']);
        $this->assertEqualsWithDelta(5.13, $line['cost'], 0.001);
        $this->assertEqualsWithDelta(5.13, $line['from_allowance'], 0.001);
        $this->assertEqualsWithDelta(94.87, $line['balance_after'], 0.001);
        $this->assertSame(['input' => 6800, 'output' => 800, 'cache_read' => 2000, 'cache_write' => 400], $line['tokens']);
        $this->assertCount(2, $line['calls']);
        $this->assertEqualsWithDelta(0.0412, $line['calls'][0]['cost_usd'], 1e-9);
        $this->assertDatabaseHas('ai_runs', ['user_id' => $this->dentist->id, 'subject_id' => $id, 'status' => 'succeeded']);
    }

    public function test_refusals_and_failures_are_recorded_but_not_charged(): void
    {
        app(CreditLedger::class)->setAllowance($this->dentist, Credits::toMicros(300), $this->dentist, null);
        $this->consult = 'refused_model';
        $this->ask();
        // A retryable error (502) re-queues the job, but what its calls cost is recorded at once.
        $this->consult = 'invalid';
        try {
            $this->ask();
            $this->fail('a retryable error is rethrown for the queue');
        } catch (AiServiceException $e) {
            $this->assertSame('ai_invalid_output', $e->errorCode);
        }
        // A budget_exhausted (402) is final: the answer fails.
        $this->consult = 'exhausted';
        $failed = $this->ask();

        $a = $this->account();
        $this->assertSame(0, $a->allowance_used_micros + $a->addon_used_micros);
        $this->assertSame(Credits::toMicros(75), $a->held_micros); // the re-queued question keeps its hold
        $usage = $this->getJson('/api/v1/me/credits/history?type=usage')->json('data');
        $this->assertCount(3, $usage);
        $this->assertTrue($usage[0]['waived'] && $usage[1]['waived'] && $usage[2]['waived']);
        $this->assertSame('failed', $usage[0]['outcome']);
        $this->assertEqualsWithDelta(6.0, $usage[0]['cost'], 0.001); // what the failed calls really cost
        $this->assertSame(0.0, (float) $usage[0]['amount']);
        $this->assertDatabaseHas('consultation_messages', ['id' => $failed, 'status' => 'failed', 'error_code' => 'budget_exhausted']);
        $this->assertDatabaseHas('ai_runs', ['user_id' => $this->dentist->id, 'subject_id' => $failed, 'status' => 'failed']);
    }

    public function test_guardrail_refusals_are_never_charged(): void
    {
        // The model's scope decision and the output guard: the calls are recorded, not charged.
        foreach (['refused_scope', 'refused_output'] as $status) {
            $this->consult = $status;
            $id = $this->ask();
            $this->assertDatabaseHas('consultation_messages', ['id' => $id, 'status' => 'refused']);
            $this->assertDatabaseHas('ai_runs', ['subject_id' => $id, 'status' => 'refused']);
            $this->getJson("/api/v1/consultation-messages/{$id}")->assertJsonPath('data.answer.refusal_reason', $status);
        }
        // The pre-filter: refused before any model call, so there is no AI run at all.
        $this->consult = 'prefilter';
        $blocked = $this->ask();
        $this->assertDatabaseHas('consultation_messages', ['id' => $blocked, 'status' => 'refused']);
        $this->assertDatabaseMissing('ai_runs', ['subject_id' => $blocked]);
        $this->getJson("/api/v1/consultation-messages/{$blocked}")->assertJsonPath('data.answer.refusal_reason', 'refused_scope');

        $a = $this->account();
        $this->assertSame(0, $a->allowance_used_micros + $a->addon_used_micros);
        $this->assertSame(0, $a->held_micros);
        $this->assertSame(3, CreditHold::query()->where('status', 'closed')->count());
        $usage = $this->getJson('/api/v1/me/credits/history?type=usage')->json('data');
        $this->assertCount(2, $usage); // the pre-filter refusal spent nothing, so it has no usage line
        $this->assertTrue($usage[0]['waived'] && $usage[1]['waived']);
    }

    public function test_without_enough_credits_the_question_is_refused_and_nothing_stored(): void
    {
        app(CreditLedger::class)->setAllowance($this->dentist, Credits::toMicros(50), $this->dentist, null);

        $this->postJson('/api/v1/consultations', ['question' => 'سؤال تجريبي عن الإفصاح'])
            ->assertStatus(402)
            ->assertJsonPath('error.code', 'credits_exhausted')
            ->assertJsonPath('error.details.available', 50)
            ->assertJsonPath('error.details.required', 75);
        $this->assertDatabaseCount('consultation_messages', 0);
        $this->assertDatabaseCount('credit_holds', 0);
        Queue::assertNothingPushed();
    }

    public function test_the_allowance_is_used_first_then_add_ons(): void
    {
        $ledger = app(CreditLedger::class);
        $ledger->setAllowance($this->dentist, Credits::toMicros(80), $this->dentist, null);
        $ledger->grantAddon($this->dentist, Credits::toMicros(100), null, null, $this->dentist, 'باقة تجريبية');

        $hold = $ledger->hold($this->dentist, 'consult', $this->dentist, Credits::toMicros(120));
        $this->assertEqualsWithDelta(60.0, Credits::fromMicros($this->account()->available()), 0.001);
        $line = $ledger->usage($hold, $this->dentist->id, Credits::toMicros(90), 'consult', 'succeeded', true);
        $ledger->release($hold);

        $this->assertSame(-Credits::toMicros(80), $line->allowance_delta_micros);
        $this->assertSame(-Credits::toMicros(10), $line->addon_delta_micros);
        $a = $this->account()->refresh();
        $this->assertSame(0, $a->allowanceRemaining());
        $this->assertSame(Credits::toMicros(90), $a->addonRemaining());
        $this->assertSame(0, $a->held_micros);
    }

    public function test_a_charge_never_exceeds_the_hold_and_holds_cannot_overspend(): void
    {
        $ledger = app(CreditLedger::class);
        $hold = $ledger->hold($this->dentist, 'consult', $this->dentist, Credits::toMicros(60));
        try {
            $ledger->hold($this->dentist, 'consult', $this->dentist, Credits::toMicros(60)); // only 40 left
            $this->fail('second hold should be refused');
        } catch (ApiException $e) {
            $this->assertSame('credits_exhausted', $e->errorCode);
        }

        $line = $ledger->usage($hold, $this->dentist->id, Credits::toMicros(70), 'consult', 'succeeded', true);
        $ledger->release($hold);
        $ledger->release($hold); // idempotent

        $this->assertSame(-Credits::toMicros(60), $line->allowance_delta_micros);
        $this->assertSame(Credits::toMicros(70), $line->cost_micros); // the real cost is still recorded
        $this->assertSame(0, $this->account()->refresh()->held_micros);
    }
}
