<?php

declare(strict_types=1);

namespace App\Modules\Cases\Http\Resources;

use App\Modules\Cases\Actions\AddCaseStage;
use App\Modules\Cases\Enums\CaseOutcome;
use App\Modules\Cases\Enums\CaseStage;
use App\Modules\Cases\Enums\CaseStatus;
use App\Modules\Cases\Models\DentalCase;
use App\Modules\Documents\Http\Resources\DocumentResource;
use App\Modules\Documents\Models\Document;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\JsonResource;

/** @mixin DentalCase */
final class CaseResource extends JsonResource
{
    /** @return array<int|string, mixed> */
    public function toArray(Request $request): array
    {
        $detail = $request->routeIs('cases.show', 'cases.store', 'cases.stages.store', 'cases.outcome');

        return [
            'id' => $this->id,
            'code' => $this->code,
            'title' => $this->title,
            'case_type' => $this->case_type->value,
            'claim_type' => $this->claim_type->value,
            'authority' => $this->authority,
            'status' => $this->status->value,
            'failure_code' => $this->when($this->failure_code !== null, $this->failure_code),
            'received_on' => $this->received_on->toDateString(),
            'created_at' => $this->created_at->toIso8601ZuluString(),
            'updated_at' => $this->updated_at->toIso8601ZuluString(),
            'submitted_for_review_at' => $this->submitted_for_review_at?->toIso8601ZuluString(),
            'approved_at' => $this->approved_at?->toIso8601ZuluString(),
            // For the cards on «الرئيسية» and «قضاياي» (loaded by the controller, no extra queries per case).
            'risk' => $this->whenLoaded('currentAnalysis', fn () => $this->currentAnalysis?->risk_level),
            'position_strength' => $this->whenLoaded('currentAnalysis', fn () => $this->currentAnalysis?->position_strength),
            'lawyer_name' => $this->whenLoaded('draft', fn () => $this->draft?->reviewer?->name),
            'root_case_id' => $this->root_case_id,
            'stage' => $this->stageKind()?->value,
            'stage_group' => $this->stageKind()?->group()->value,
            // The case list shows one card per case: its stages, so the card can show where the latest one is.
            'stages' => $this->when($detail || $this->relationLoaded('laterStages'), fn (): array => $this->stagesSummary($detail)),
            $this->mergeWhen($detail, fn (): array => [
                'complaint_no' => $this->complaint_no,
                'procedure' => $this->procedure,
                'procedure_date' => $this->procedure_date->toDateString(),
                'patient_code' => $this->patient_code,
                'facts' => $this->facts_masked,
                'masked_entities' => (object) $this->facts_entity_counts,
                'documents' => DocumentResource::collection(Document::query()->where('case_id', $this->id)->orderBy('created_at')->get()),
                'stage_data' => (object) ($this->stage_data ?? []),
                // The documents this stage's file needs: a checklist in the app.
                'requirements' => $this->stageKind()?->documents() ?? [],
                'outcome' => $this->outcomeOf(),
                'actions' => [
                    // A settlement is guidance only: nothing to upload or analyse.
                    'can_upload_documents' => $this->status->acceptsDocuments() && ! $this->guidanceOnly(),
                    'next_statuses' => $this->guidanceOnly() ? [] : array_map(fn ($s) => $s->value, $this->status->allowedNext()),
                    ...$this->stageActions(),
                ],
            ]),
        ];
    }

    /** @return list<array<string, mixed>> */
    private function stagesSummary(bool $detail): array
    {
        $chain = $detail ? $this->resource->chain() : collect([$this->resource])->concat($this->laterStages);

        return $chain->values()->map(fn (DentalCase $c, int $i): array => [
            'id' => $c->id,
            'no' => $i + 1,
            'code' => $c->code,
            'stage' => $c->stageKind()?->value,
            'stage_group' => $c->stageKind()?->group()->value,
            'status' => $c->status->value,
            'received_on' => $c->received_on->toDateString(),
            'approved_at' => $c->approved_at?->toIso8601ZuluString(),
        ])->all();
    }

    /** @return array{value: string, note: string|null, recorded_at: string|null}|null */
    private function outcomeOf(): ?array
    {
        $root = $this->resource->isFirstStage() ? $this->resource : $this->resource->root()->first();
        if ($root?->outcome === null) {
            return null;
        }

        return ['value' => $root->outcome->value, 'note' => $root->outcome_note, 'recorded_at' => $root->outcome_at?->toIso8601ZuluString()];
    }

    /**
     * @return array{can_add_stage: bool, stage_types: list<array{value: string, group: string, available: bool}>, next_stages: list<string>, can_record_outcome: bool, outcome_options: list<string>}
     */
    private function stageActions(): array
    {
        $chain = $this->resource->chain();
        $root = $chain->first();
        $latest = $chain->last();
        $open = $root?->outcome === null;
        $latestKind = $latest?->stageKind();

        return [
            'can_add_stage' => $open && $latest !== null && ($latest->status === CaseStatus::Approved || $latest->guidanceOnly()) && $chain->count() < AddCaseStage::MAX_STAGES,
            'stage_types' => array_map(fn (CaseStage $s): array => ['value' => $s->value, 'group' => $s->group()->value, 'available' => true], CaseStage::cases()),
            // Where the complaint usually goes next: the app suggests these first.
            'next_stages' => array_map(fn (CaseStage $s): string => $s->value, $latestKind?->usualNext() ?? []),
            // The outcome can be recorded (or changed) once a stage has an approved reply, or after a settlement.
            'can_record_outcome' => $chain->contains(fn (DentalCase $c): bool => $c->status === CaseStatus::Approved || $c->guidanceOnly()),
            // The outcomes that fit the latest stage first, then the rest.
            'outcome_options' => array_values(array_unique(array_map(
                fn (CaseOutcome $o): string => $o->value,
                [...($latestKind?->group()->outcomes() ?? []), ...CaseOutcome::cases()],
            ))),
        ];
    }
}
