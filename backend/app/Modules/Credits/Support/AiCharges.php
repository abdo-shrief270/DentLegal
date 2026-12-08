<?php

declare(strict_types=1);

namespace App\Modules\Credits\Support;

use App\Modules\Credits\Models\CreditHold;
use App\Modules\Pipeline\Models\AiRun;
use App\Modules\Pipeline\Support\AiRunRecorder;
use Illuminate\Database\Eloquent\Model;
use Illuminate\Support\Facades\DB;

/** Glue between an ai-svc `run` and the dentist's credits: one history line plus its ai_runs rows, written together. */
final class AiCharges
{
    public function __construct(private readonly CreditLedger $ledger, private readonly AiRunRecorder $recorder) {}

    /** What is left on the hold, in USD, for ai-svc's budget_usd (optionally capped). Null without a hold: no cap. */
    public static function budgetUsd(?CreditHold $hold, ?int $capMicros = null): ?float
    {
        if ($hold === null) {
            return null;
        }
        $micros = $capMicros !== null ? min($hold->remaining(), $capMicros) : $hold->remaining();

        return Credits::microsToUsd(max(1, $micros));
    }

    /**
     * @param  array<string, mixed>  $run  ai-svc's {llm: [...], ...}
     * @param  list<array<string, mixed>>  $sources
     * @param  bool  $charge  true when the request produced a result; failures and refusals are recorded but not charged
     * @return AiRun|null the last call's row, or null when no call was made
     */
    public function record(
        ?CreditHold $hold,
        string $userId,
        array $run,
        array $sources,
        string $runStatus,
        ?Model $runSubject,
        string $operation,
        bool $charge,
        ?Model $usageSubject = null,
        ?string $caseId = null,
    ): ?AiRun {
        $calls = $run['llm'] ?? [];
        if (! is_array($calls) || $calls === []) {
            return null;
        }
        $cost = array_sum(array_map(fn (array $c): int => Credits::usdToMicros((float) ($c['cost_usd'] ?? 0)), $calls));

        return DB::transaction(function () use ($hold, $userId, $run, $sources, $runStatus, $runSubject, $operation, $charge, $usageSubject, $caseId, $cost): ?AiRun {
            $line = $this->ledger->usage($hold, $userId, $cost, $operation, $runStatus, $charge, $usageSubject ?? $runSubject, $caseId);

            return $this->recorder->record($run, $sources, $runStatus, $runSubject, $userId, $line->id);
        });
    }
}
