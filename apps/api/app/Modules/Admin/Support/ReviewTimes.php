<?php

declare(strict_types=1);

namespace App\Modules\Admin\Support;

use Illuminate\Support\Facades\DB;

/**
 * «زمن المراجعة»: how long cases wait for a lawyer. Submitted (cases.submitted_for_review_at) → claimed
 * (drafts.claimed_at) → approved (drafts.approved_at), in hours, with the queue as it is now and per lawyer.
 */
final class ReviewTimes
{
    /** @return array<string, mixed> */
    public function report(string $range): array
    {
        $days = AiCosts::RANGES[$range] ?? 30;
        $from = now()->subDays($days);
        $hours = fn (string $a, string $b): string => "extract(epoch from ({$b} - {$a})) / 3600";
        $p = fn (string $expr, string $q): string => "percentile_cont({$q}) within group (order by {$expr})";

        $approved = DB::table('drafts')->join('cases', 'cases.id', '=', 'drafts.case_id')
            ->whereNotNull('drafts.approved_at')->whereNotNull('cases.submitted_for_review_at')->where('drafts.approved_at', '>=', $from);
        $toClaim = $hours('cases.submitted_for_review_at', 'drafts.claimed_at');
        $toApprove = $hours('cases.submitted_for_review_at', 'drafts.approved_at');
        $reviewing = $hours('drafts.claimed_at', 'drafts.approved_at');
        $t = (clone $approved)->selectRaw(
            "count(*) as n, {$p($toClaim, '0.5')} as claim_p50, {$p($toClaim, '0.9')} as claim_p90,
             {$p($toApprove, '0.5')} as approve_p50, {$p($toApprove, '0.9')} as approve_p90"
        )->first();

        $waiting = DB::table('cases')->join('drafts', 'drafts.case_id', '=', 'cases.id')->where('cases.status', 'lawyer_review')->whereNull('cases.deleted_at');
        $oldest = (clone $waiting)->whereNull('drafts.claimed_at')->min('cases.submitted_for_review_at');

        $lawyers = (clone $approved)->join('users', 'users.id', '=', 'drafts.reviewer_id')
            ->selectRaw("users.id, users.name, count(*) as approved, {$p($reviewing, '0.5')} as review_p50, {$p($toApprove, '0.5')} as total_p50")
            ->groupBy('users.id', 'users.name')->orderByDesc('approved')->get()
            ->map(fn (object $r): array => ['id' => (string) $r->id, 'name' => (string) $r->name, 'approved' => (int) $r->approved,
                'review_hours_p50' => self::h($r->review_p50), 'total_hours_p50' => self::h($r->total_p50)])->all();

        return [
            'range' => array_key_exists($range, AiCosts::RANGES) ? $range : '30d',
            'approved' => (int) $t->n,
            'hours_to_claim' => ['p50' => self::h($t->claim_p50), 'p90' => self::h($t->claim_p90)],
            'hours_to_approve' => ['p50' => self::h($t->approve_p50), 'p90' => self::h($t->approve_p90)],
            'queue' => [
                'waiting' => (clone $waiting)->whereNull('drafts.claimed_at')->count(),
                'in_review' => (clone $waiting)->whereNotNull('drafts.claimed_at')->count(),
                'oldest_waiting_hours' => $oldest === null ? null : round(now()->parse($oldest)->diffInMinutes(now()) / 60, 1),
            ],
            'lawyers' => $lawyers,
        ];
    }

    private static function h(mixed $v): ?float
    {
        return $v === null ? null : round((float) $v, 1);
    }
}
