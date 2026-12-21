<?php

declare(strict_types=1);

namespace App\Modules\Cases\Http\Controllers;

use App\Modules\Cases\Actions\AddCaseStage;
use App\Modules\Cases\Actions\CreateCase;
use App\Modules\Cases\Actions\RecordCaseOutcome;
use App\Modules\Cases\Enums\CaseOutcome;
use App\Modules\Cases\Enums\CaseStage;
use App\Modules\Cases\Enums\CaseStatus;
use App\Modules\Cases\Http\Requests\StoreCaseRequest;
use App\Modules\Cases\Http\Resources\CaseResource;
use App\Modules\Cases\Models\DentalCase;
use App\Modules\Cases\Support\StageData;
use App\Modules\Identity\Models\User;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Resources\Json\AnonymousResourceCollection;
use Illuminate\Support\Facades\Gate;
use Illuminate\Validation\Rule;

final class CaseController
{
    /** The dentist's cases, most recently updated first, cursor-paginated. */
    public function index(Request $request): AnonymousResourceCollection
    {
        Gate::authorize('viewAny', DentalCase::class);
        $request->validate([
            'status' => ['nullable', Rule::enum(CaseStatus::class)],
            'per_page' => ['nullable', 'integer', 'between:1,50'],
        ]);
        /** @var User $user */
        $user = $request->user();

        // One card per case: later stages are listed inside their first stage.
        $cases = DentalCase::query()
            ->where('dentist_id', $user->id)->whereNull('root_case_id')
            ->when($request->filled('status'), fn ($q) => $q->where('status', $request->string('status')->toString()))
            ->with(['currentAnalysis', 'draft.reviewer', 'laterStages'])
            ->orderByDesc('updated_at')->orderByDesc('id')
            ->cursorPaginate($request->integer('per_page', 20));

        return CaseResource::collection($cases);
    }

    public function store(StoreCaseRequest $request, CreateCase $action): JsonResponse
    {
        Gate::authorize('create', DentalCase::class);
        /** @var User $user */
        $user = $request->user();

        return (new CaseResource($action($user, $request->validated())))->response()->setStatusCode(201);
    }

    public function show(DentalCase $case): CaseResource
    {
        Gate::authorize('view', $case);

        return new CaseResource($case->load(['currentAnalysis', 'draft.reviewer']));
    }

    /** «إضافة مرحلة»: the next procedural stage; the app then uploads its documents and starts the analysis. */
    public function addStage(Request $request, DentalCase $case, AddCaseStage $action): JsonResponse
    {
        Gate::authorize('update', $case);
        Gate::authorize('create', DentalCase::class);
        $stage = CaseStage::tryFrom((string) $request->input('stage'));
        $data = $request->validate([
            'stage' => ['required', Rule::enum(CaseStage::class)],
            // A settlement asks for no data: its date defaults to today.
            'received_on' => [$stage === CaseStage::Settlement ? 'nullable' : 'required', 'date_format:Y-m-d', 'before_or_equal:today'],
            'authority' => ['nullable', 'string', 'max:200'],
            'reference_no' => ['nullable', 'string', 'max:60'],
            'notes' => ['nullable', 'string', 'max:8000'],
            ...($stage !== null ? StageData::rules($stage) : []),
        ]);
        /** @var User $user */
        $user = $request->user();

        return (new CaseResource($action($user, $case, $data)->load(['currentAnalysis', 'draft.reviewer'])))->response()->setStatusCode(201);
    }

    /** «النتيجة النهائية»: how the case ended; null clears it. */
    public function outcome(Request $request, DentalCase $case, RecordCaseOutcome $action): CaseResource
    {
        Gate::authorize('update', $case);
        $data = $request->validate([
            'outcome' => ['present', 'nullable', Rule::enum(CaseOutcome::class)],
            'note' => ['nullable', 'string', 'max:1000'],
        ]);
        /** @var User $user */
        $user = $request->user();
        $action($user, $case, isset($data['outcome']) ? CaseOutcome::from($data['outcome']) : null, $data['note'] ?? null);

        return new CaseResource($case->refresh()->load(['currentAnalysis', 'draft.reviewer']));
    }
}
