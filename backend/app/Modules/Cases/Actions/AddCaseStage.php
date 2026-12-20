<?php

declare(strict_types=1);

namespace App\Modules\Cases\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Cases\Enums\CaseStage;
use App\Modules\Cases\Enums\CaseStatus;
use App\Modules\Cases\Models\DentalCase;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use App\Support\Api\FieldErrors;
use App\Support\Masking\PatternMasker;
use Illuminate\Support\Carbon;
use Illuminate\Support\Facades\DB;

/**
 * «إضافة مرحلة»: the next procedural stage of a case (POST /cases/{case}/stages). It becomes its own case row that
 * copies the first stage's details, holds only what is new (notes, documents), and goes through the usual analysis,
 * draft, review and credits. One stage at a time: the latest must be approved by the lawyer first, and a case with a
 * recorded outcome is closed.
 */
final class AddCaseStage
{
    public const MAX_STAGES = 10;

    public function __construct(private readonly PatternMasker $masker, private readonly AuditLogger $audit) {}

    /** @param array{stage: string, received_on: string, reference_no?: string|null, notes?: string|null} $data */
    public function __invoke(User $dentist, DentalCase $case, array $data): DentalCase
    {
        $stage = CaseStage::from($data['stage']);
        if (! $stage->available()) {
            throw new ApiException(422, 'stage_template_pending', 'نموذج هذه المرحلة لم يُعتمد بعد. ستتوفر عند اعتماد نموذجها.');
        }
        $masked = $this->masker->mask(trim((string) ($data['notes'] ?? '')));

        return DB::transaction(function () use ($dentist, $case, $data, $stage, $masked): DentalCase {
            /** @var DentalCase $root */
            $root = DentalCase::query()->whereKey($case->rootId())->lockForUpdate()->firstOrFail();
            if ($root->outcome !== null) {
                throw ApiException::invalidState('سُجّلت نتيجة نهائية لهذه القضية، فلا تُضاف إليها مراحل جديدة.');
            }
            $chain = $root->chain();
            /** @var DentalCase $latest */
            $latest = $chain->last();
            if ($latest->status !== CaseStatus::Approved) {
                throw ApiException::invalidState('أكمل المرحلة الحالية حتى يعتمدها المحامي قبل إضافة مرحلة جديدة.');
            }
            if ($chain->count() >= self::MAX_STAGES) {
                throw ApiException::invalidState('بلغت القضية الحد الأقصى لعدد المراحل.');
            }
            if (Carbon::parse($data['received_on'])->lt($latest->received_on)) {
                FieldErrors::fail('received_on', 'after_previous_stage', 'يجب ألا يسبق تاريخ المرحلة تاريخ المرحلة السابقة.');
            }
            $reference = trim((string) ($data['reference_no'] ?? ''));

            $next = DentalCase::query()->create([
                'code' => $root->code.'-'.($chain->count() + 1),
                'dentist_id' => $dentist->id,
                'root_case_id' => $root->id,
                'parent_case_id' => $latest->id,
                'stage' => $stage,
                'case_type' => $root->case_type,
                'claim_type' => $root->claim_type,
                'authority' => $root->authority,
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
