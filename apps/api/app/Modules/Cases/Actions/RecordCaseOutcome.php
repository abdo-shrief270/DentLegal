<?php

declare(strict_types=1);

namespace App\Modules\Cases\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Cases\Enums\CaseOutcome;
use App\Modules\Cases\Enums\CaseStatus;
use App\Modules\Cases\Models\DentalCase;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use App\Support\Masking\PatternMasker;
use Illuminate\Support\Facades\DB;

/**
 * «النتيجة النهائية» (PUT /cases/{case}/outcome): how the case ended, stored on the first stage for the whole case. It
 * can be recorded once a stage has an approved reply (or after a settlement, which has none), changed later, or
 * cleared (null) to reopen the case for new stages.
 */
final class RecordCaseOutcome
{
    public function __construct(private readonly PatternMasker $masker, private readonly AuditLogger $audit) {}

    public function __invoke(User $dentist, DentalCase $case, ?CaseOutcome $outcome, ?string $note): DentalCase
    {
        return DB::transaction(function () use ($dentist, $case, $outcome, $note): DentalCase {
            /** @var DentalCase $root */
            $root = DentalCase::query()->whereKey($case->rootId())->lockForUpdate()->firstOrFail();
            if (! $root->chain()->contains(fn (DentalCase $c): bool => $c->status === CaseStatus::Approved || $c->guidanceOnly())) {
                throw ApiException::invalidState('تُسجّل النتيجة النهائية بعد اعتماد رد واحد على الأقل في القضية.');
            }
            $note = trim((string) $note);
            $root->update([
                'outcome' => $outcome,
                'outcome_note' => $outcome !== null && $note !== '' ? $this->masker->mask($note)->text : null,
                'outcome_at' => $outcome !== null ? now() : null,
            ]);
            $this->audit->record($outcome !== null ? 'case.outcome_recorded' : 'case.outcome_cleared', $dentist, $root, ['outcome' => $outcome?->value]);

            return $root;
        });
    }
}
