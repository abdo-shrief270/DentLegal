<?php

declare(strict_types=1);

namespace App\Modules\Consultations\Jobs;

use App\Modules\Ai\AiService;
use App\Modules\Ai\AiServiceException;
use App\Modules\Cases\Models\DentalCase;
use App\Modules\Citations\Support\CitationRecorder;
use App\Modules\Consultations\Models\Consultation;
use App\Modules\Consultations\Models\ConsultationMessage;
use App\Modules\Credits\Models\CreditHold;
use App\Modules\Credits\Support\AiCharges;
use App\Modules\Credits\Support\CreditLedger;
use App\Modules\Pipeline\Models\Analysis;
use Illuminate\Contracts\Queue\ShouldQueue;
use Illuminate\Foundation\Queue\Queueable;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Throwable;

/**
 * Answers one question (PROJECT1_PLAN.md §5.7): full masking with the thread's placeholder numbering → ai-svc
 * /v1/consult with the last answered turns → the answer row becomes answered or refused. The app polls the row;
 * answers usually take 10–25 s, so retries are short. Definitive failures end as `failed` with a code.
 * Credits: the hold made when the question was asked caps ai-svc's spend; the exact cost is charged on an answer,
 * recorded but not charged on a refusal or failure, and the rest of the hold released.
 */
final class AnswerConsultation implements ShouldQueue
{
    use Queueable;

    public int $tries = 3;

    /** @var list<int> */
    public array $backoff = [5, 15];

    public int $timeout = 150;

    public function __construct(public string $messageId)
    {
        $this->onQueue('ai')->onConnection(config('dentlegal.queues.long_connection'));
    }

    public function handle(AiService $ai, AiCharges $charges, CreditLedger $ledger): void
    {
        $answer = ConsultationMessage::query()->with(['question', 'consultation.user.dentistProfile'])->findOrFail($this->messageId);
        $question = $answer->question;
        if ($answer->status !== 'pending' || $question === null) {
            return;
        }
        $consultation = $answer->consultation;
        $dentist = ['name' => $consultation->user->name, 'license_no' => $consultation->user->dentistProfile?->scfhs_license_no];
        $hold = CreditHold::forSubject($answer);

        try {
            $masked = $ai->mask([(string) $question->text_masked], [], $consultation->placeholder_state, $dentist);
            DB::transaction(function () use ($question, $consultation, $masked): void {
                $question->update(['text_masked' => $masked->texts[0]]);
                $consultation->update(['placeholder_state' => $masked->placeholderState]);
            });

            $response = $ai->consult(
                $masked->texts[0], $this->history($answer), AiCharges::budgetUsd($hold),
                function (string $text) use ($answer): void {
                    Cache::put(self::partialKey($answer->id), $text, now()->addMinutes(5));
                },
                $consultation->case_id === null ? null : $this->caseContext($consultation),
            );
        } catch (AiServiceException $e) {
            if ($e->retryable && $this->attempts() < $this->tries) {
                // Calls made before the error are recorded now (not charged); the retry starts afresh.
                $charges->record($hold, $consultation->user_id, $e->run, [], 'failed', $answer, self::operation($consultation), false, caseId: $consultation->case_id);
                throw $e;
            }
            $this->markFailed($e->errorCode, $e->run);

            return;
        }

        Cache::forget(self::partialKey($answer->id));
        $refused = str_starts_with((string) ($response['status'] ?? ''), 'refused');
        DB::transaction(function () use ($answer, $response, $refused, $charges, $ledger, $hold, $consultation): void {
            $run = $charges->record(
                $hold, $consultation->user_id, $response['run'] ?? [], $response['sources'] ?? [], $refused ? 'refused' : 'succeeded', $answer,
                self::operation($consultation), ! $refused, caseId: $consultation->case_id,
            );
            $ledger->release($hold);
            $answer->update([
                'status' => $refused ? 'refused' : 'answered',
                'answer_json' => [
                    ...($response['answer'] ?? []),
                    'refusal_reason' => $refused ? $response['status'] : null,
                    'needs_attention' => ($response['status'] ?? null) === 'needs_attention',
                    'sources' => $this->citedSources($response),
                ],
                'ai_run_id' => $run?->id,
                'answered_at' => now(),
            ]);
            if (! $refused && $answer->answer_json !== null) {
                CitationRecorder::consult($answer->id, $answer->answer_json);
            }
        });
    }

    public function failed(?Throwable $e): void
    {
        $this->markFailed($e instanceof AiServiceException ? $e->errorCode : 'internal_error');
    }

    /** @param  array<string, mixed>  $run  the calls made before the failure: recorded, not charged */
    private function markFailed(string $code, array $run = []): void
    {
        DB::transaction(function () use ($code, $run): void {
            $answer = ConsultationMessage::query()->with('consultation')->whereKey($this->messageId)->where('status', 'pending')->lockForUpdate()->first();
            if ($answer === null) {
                return;
            }
            $answer->update(['status' => 'failed', 'error_code' => $code, 'answered_at' => now()]);
            Cache::forget(self::partialKey($answer->id));
            $hold = CreditHold::forSubject($answer);
            $c = $answer->consultation;
            app(AiCharges::class)->record($hold, $c->user_id, $run, [], 'failed', $answer, self::operation($c), false, caseId: $c->case_id);
            app(CreditLedger::class)->release($hold);
        });
    }

    /** The answer text written so far, while Claude writes it (the app shows it on the pending answer). */
    public static function partialKey(string $messageId): string
    {
        return 'consult:partial:'.$messageId;
    }

    /** Credit-ledger operation: a case thread's questions show as «سؤال عن قضية» in the usage history. */
    private static function operation(Consultation $consultation): string
    {
        return $consultation->case_id === null ? 'consult' : 'case_ask';
    }

    /**
     * The case's facts and its current analysis (both masked), and the analysis's sources.
     *
     * @return array{facts: string, analysis_summary: string, source_chunk_ids: list<int>}
     */
    private function caseContext(Consultation $consultation): array
    {
        $case = DentalCase::query()->findOrFail($consultation->case_id);
        $analysis = Analysis::query()->where('case_id', $case->id)->where('is_current', true)->first();
        $result = $analysis->result_json ?? [];
        $points = fn (string $key): string => implode("\n", array_map(fn (array $i): string => '- '.($i['text'] ?? ''), array_slice((array) ($result[$key] ?? []), 0, 6)));
        $summary = implode("\n", array_filter([
            $analysis === null ? null : "قوة الموقف: {$analysis->position_strength}/100 · المخاطر: {$analysis->risk_level}",
            (string) ($result['summary'] ?? ''),
            ($s = $points('strengths')) !== '' ? "نقاط القوة:\n{$s}" : null,
            ($w = $points('weaknesses')) !== '' ? "نقاط الضعف:\n{$w}" : null,
            ($a = $points('recommended_actions')) !== '' ? "الإجراءات الموصى بها:\n{$a}" : null,
        ]));

        return [
            'facts' => mb_substr("{$case->title}\n{$case->procedure}\n{$case->facts_masked}", 0, 8000),
            'analysis_summary' => mb_substr($summary, 0, 4000),
            'source_chunk_ids' => array_map('intval', $analysis->source_chunk_ids ?? []),
        ];
    }

    /**
     * The last answered turns before this question, oldest first, as plain text (§5.7: history is context only).
     *
     * @return list<array{question: string, answer: string}>
     */
    private function history(ConsultationMessage $answer): array
    {
        $turns = ConsultationMessage::query()->with('question')
            ->where('consultation_id', $answer->consultation_id)->where('role', 'assistant')->where('status', 'answered')
            ->where('id', '<', $answer->id) // UUID v7: ordered by creation, finer than the timestamp's second
            ->orderByDesc('id')->limit((int) config('dentlegal.consultant.history_turns'))->get()->reverse();

        return $turns->map(fn (ConsultationMessage $m): array => [
            'question' => mb_substr((string) $m->question?->text_masked, 0, 2000),
            'answer' => mb_substr(implode("\n", array_column($m->answer_json['paragraphs'] ?? [], 'text')), 0, 4000),
        ])->values()->all();
    }

    /**
     * Only the sources the answer cites, for the «المصادر» chips; retrieval scores stay in ai_run_sources.
     *
     * @param  array<string, mixed>  $response
     * @return list<array<string, mixed>>
     */
    private function citedSources(array $response): array
    {
        $cited = [];
        foreach ($response['answer']['paragraphs'] ?? [] as $paragraph) {
            foreach ($paragraph['citations'] ?? [] as $citation) {
                if (($citation['verified'] ?? false) && isset($citation['chunk_id'])) {
                    $cited[(int) $citation['chunk_id']] = true;
                }
            }
        }

        return array_values(array_map(
            fn (array $s): array => ['ref' => $s['ref'] ?? null, 'chunk_id' => (int) $s['chunk_id'], 'label' => $s['label'] ?? null, 'law' => $s['law'] ?? null],
            array_filter($response['sources'] ?? [], fn (array $s): bool => isset($cited[(int) ($s['chunk_id'] ?? 0)])),
        ));
    }
}
