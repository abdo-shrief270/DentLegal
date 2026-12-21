<?php

declare(strict_types=1);

namespace App\Modules\Pipeline\Support;

use App\Modules\Cases\Models\DentalCase;
use App\Modules\Cases\Support\StageData;
use App\Modules\Documents\Models\Document;

/**
 * The masked case payload sent to ai-svc (/v1/case/analyze and /v1/case/draft). Only masked text is ever included.
 * A later stage carries the first stage's facts followed by what is new in this stage, and the documents of every
 * stage up to it, so the model sees the whole file.
 */
final class CaseBundle
{
    /** @return array<string, string> */
    public static function case(DentalCase $case): array
    {
        return [
            'case_type' => $case->case_type->value,
            'claim_type' => $case->claim_type->value,
            'authority' => (string) $case->authority,
            'complaint_no' => (string) $case->complaint_no,
            'received_on' => $case->received_on->toDateString(),
            'title' => (string) $case->title,
            'procedure' => (string) $case->procedure,
            'procedure_date' => $case->procedure_date->toDateString(),
            'patient_code' => (string) $case->patient_code,
            'facts' => self::facts($case),
        ];
    }

    private static function facts(DentalCase $case): string
    {
        $details = StageData::describe($case->stage_data ?? []);
        if ($case->isFirstStage()) {
            if ($case->stage === null) {
                return $case->facts_masked;
            }

            return $case->facts_masked."\n\nالمرحلة الحالية: {$case->stage->label()}.".($details === '' ? '' : "\n".$details);
        }
        $root = $case->root()->firstOrFail();
        $stage = $case->stage?->label() ?? '';
        $notes = trim($case->facts_masked);

        return $root->facts_masked."\n\nالمرحلة الحالية: {$stage} (ورد الطلب بتاريخ {$case->received_on->toDateString()}، الجهة: {$case->authority}، الرقم: {$case->complaint_no})."
            .($details === '' ? '' : "\n".$details)
            .($notes === '' ? '' : "\nمستجدات هذه المرحلة:\n".$notes);
    }

    /** @return list<array<string, mixed>> */
    public static function documents(DentalCase $case): array
    {
        return Document::query()->whereIn('case_id', $case->chainIdsUpToHere())->where('ocr_status', 'done')->orderBy('created_at')->orderBy('id')->with('pages')->get()
            ->map(fn (Document $d): array => [
                'document_id' => $d->id,
                'kind' => $d->kind->value,
                'name' => $d->original_name,
                'ocr_confidence' => $d->ocr_confidence,
                'pages' => $d->pages->map(fn ($p): array => ['page_no' => $p->page_no, 'document_page_id' => $p->id, 'text' => $p->text_masked])->values()->all(),
            ])->values()->all();
    }
}
