<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Http\Requests\StoreConsentRequest;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Records\ConsentDirectory;
use App\Modules\Consent\Records\ConsentPresenter;
use App\Modules\Consent\Records\CreateConsent;
use App\Modules\Consent\Records\PreviewConsent;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Consent\Support\CursorMeta;
use App\Modules\Consent\Support\ValidationMessages;
use Illuminate\Database\Eloquent\Builder;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * Consent records of the acting doctor in the selected clinic (docs/dental-consent-api.md §8, plan stories
 * C5.1–C5.3). Employees need `consents.prepare` to create and preview, `consents.view` to list and read.
 */
final class ConsentController
{
    public function store(StoreConsentRequest $request, CreateConsent $create): JsonResponse
    {
        $consents = ConsentDirectory::forAnyOf(ConsentScope::from($request), StaffPermission::ConsentsPrepare);
        $record = $create($consents, $request->newConsent(), $request->idempotencyKey());

        return response()->json(['data' => ConsentPresenter::consent($record)], 201);
    }

    public function index(Request $request): JsonResponse
    {
        $consents = ConsentDirectory::forAnyOf(ConsentScope::from($request), StaffPermission::ConsentsView);
        $filters = $request->validate([
            'status' => ['sometimes', 'nullable', 'in:draft,awaiting_patient_review,awaiting_fingerprint,awaiting_signature,awaiting_doctor_finalization,declined,signed,withdrawn,superseded'],
            'patient_id' => ['sometimes', 'nullable', 'uuid'],
            'kind' => ['sometimes', 'nullable', 'in:treatment,general,ga,withdrawal,addendum'],
            'per_page' => ['sometimes', 'integer', 'between:1,50'],
        ], ValidationMessages::with());

        $page = $consents->presentable()
            ->when($filters['status'] ?? null, fn (Builder $q, string $v) => $q->where('consent_records.status', $v))
            ->when($filters['patient_id'] ?? null, fn (Builder $q, string $v) => $q->where('consent_records.patient_id', strtolower($v)))
            ->when($filters['kind'] ?? null, fn (Builder $q, string $v) => $q->where('consent_records.kind', $v))
            ->orderByDesc('consent_records.created_at')->orderByDesc('consent_records.id')
            ->cursorPaginate((int) ($filters['per_page'] ?? 20));

        return response()->json([
            'data' => collect($page->items())->map(fn (ConsentRecord $c): array => ConsentPresenter::summary($c))->values(),
            'meta' => CursorMeta::of($page),
        ]);
    }

    public function show(Request $request, string $consent): JsonResponse
    {
        $record = ConsentDirectory::forAnyOf(ConsentScope::from($request), StaffPermission::ConsentsView)->findOrFail($consent);

        return response()->json(['data' => ConsentPresenter::consent($record)]);
    }

    public function preview(Request $request, string $consent, PreviewConsent $preview): JsonResponse
    {
        $consents = ConsentDirectory::forAnyOf(ConsentScope::from($request), StaffPermission::ConsentsPrepare);

        return response()->json(['data' => $preview($consents, strtolower($consent))]);
    }
}
