<?php

declare(strict_types=1);

namespace App\Modules\Cases\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Cases\Enums\CaseStage;
use App\Modules\Cases\Enums\CaseStatus;
use App\Modules\Cases\Models\DentalCase;
use App\Modules\Cases\Support\StageData;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use App\Support\Api\FieldErrors;
use App\Support\Masking\PatternMasker;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

/**
 * «إضافة مرحلة»: the next stage of a case (POST /cases/{case}/stages). It becomes its own case row that copies the
 * first stage's details, holds only what is new (the body it answers, its reference, its stage data, notes and
 * documents), and goes through the usual analysis, draft, review and credits; a settlement is guidance only. One
 * stage at a time: the latest must be approved by the lawyer first (or be a settlement), and a case with a recorded
 * outcome is closed.
 */
final class AddCaseStage
{
    public const MAX_STAGES = 10;

    public function __construct(private readonly PatternMasker $masker, private readonly AuditLogger $audit) {}

    /**
     * @param  array{stage: string, received_on?: string|null, authority?: string|null, reference_no?: string|null, notes?: string|null, stage_data?: array<string, mixed>|null}  $data
     */
    public function __invoke(User $dentist, DentalCase $case, array $data): DentalCase
    {
        $stage = CaseStage::from($data['stage']);
        $masked = $this->masker->mask(trim((string) ($data['notes'] ?? '')));
        $stageData = StageData::clean($stage, $data['stage_data'] ?? null, $this->masker);
        $data['received_on'] ??= now()->toDateString();

        return DB::transaction(function () use ($dentist, $case, $data, $stage, $masked, $stageData): DentalCase {
            /** @var DentalCase $root */
            $root = DentalCase::query()->whereKey($case->rootId())->lockForUpdate()->firstOrFail();
            if ($root->outcome !== null) {
                throw ApiException::invalidState('سُجّلت نتيجة نهائية لهذه القضية، فلا تُضاف إليها مراحل جديدة.');
            }
            $chain = $root->chain();
            /** @var DentalCase $latest */
            $latest = $chain->last();
            if ($latest->status !== CaseStatus::Approved && ! $latest->guidanceOnly()) {
                throw ApiException::invalidState('أكمل المرحلة الحالية حتى يعتمدها المحامي قبل إضافة مرحلة جديدة.');
            }
            if ($chain->count() >= self::MAX_STAGES) {
                throw ApiException::invalidState('بلغت القضية الحد الأقصى لعدد المراحل.');
            }
            if (Carbon::parse($data['received_on'])->lt($latest->received_on)) {
                FieldErrors::fail('received_on', 'after_previous_stage', 'يجب ألا يسبق تاريخ المرحلة تاريخ المرحلة السابقة.');
            }
            $reference = trim((string) ($data['reference_no'] ?? ''));
            $authority = trim((string) ($data['authority'] ?? ''));

            $next = DentalCase::query()->create([
                'code' => $root->code.'-'.($chain->count() + 1),
                'dentist_id' => $dentist->id,
                'root_case_id' => $root->id,
                'parent_case_id' => $latest->id,
                'stage' => $stage,
                'stage_data' => $stageData ?: null,
                'case_type' => $root->case_type,
                'claim_type' => $root->claim_type,
                'authority' => $authority !== '' ? $authority : $root->authority,
                'complaint_no' => $reference !== '' ? $reference : $root->complaint_no,
                'received_on' => $data['received_on'],
                'title' => $root->title,
                'procedure' => $root->procedure,
                'procedure_date' => $root->procedure_date,
                'patient_code' => $root->patient_code,
                'facts_masked' => $masked->text,
                'facts_entity_counts' => $masked->entityCounts,
            ]);
            $root->touch();
            $this->audit->record('case.stage_added', $dentist, $next, ['root_case_id' => $root->id, 'stage' => $stage->value, 'masked_entities' => $masked->entityCounts]);

            return $next;
        });
    }
}
