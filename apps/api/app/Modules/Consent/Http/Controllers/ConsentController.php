<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Http\Requests\StoreConsentRequest;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Patients\PatientDirectory;
use App\Modules\Consent\Records\ConsentDirectory;
use App\Modules\Consent\Records\ConsentPresenter;
use App\Modules\Consent\Records\ConsentSearch;
use App\Modules\Consent\Records\CreateConsent;
use App\Modules\Consent\Records\PreviewConsent;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Consent\Support\CursorMeta;
use Illuminate\Database\Eloquent\ModelNotFoundException;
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

    /** Search (§12.4): every filter optional and AND-ed, always inside the caller's doctor and clinic. */
    public function index(Request $request): JsonResponse
    {
        $consents = ConsentDirectory::forAnyOf(ConsentScope::from($request), StaffPermission::ConsentsView);
        $search = ConsentSearch::fromRequest($consents, $request);
        $page = $search->query()->cursorPaginate($search->perPage());

        return response()->json([
            'data' => collect($page->items())->map(fn (ConsentRecord $c): array => ConsentPresenter::summary($c))->values(),
            'meta' => CursorMeta::of($page),
        ]);
    }

    /** `GET /dc/patients/{patient}/consents` (§12.4): all of the patient's records, newest first. */
    public function forPatient(Request $request, string $patient): JsonResponse
    {
        $scope = ConsentScope::from($request);
        $consents = ConsentDirectory::forAnyOf($scope, StaffPermission::ConsentsView);
        $patientId = strtolower($patient);
        if (! PatientDirectory::for($scope)->query()->whereKey($patientId)->exists()) {
            throw new ModelNotFoundException;
        }
        $records = $consents->presentable()->where('consent_records.patient_id', $patientId)
            ->orderByDesc('consent_records.created_at')->orderByDesc('consent_records.id')->get();

        return response()->json(['data' => $records->map(fn (ConsentRecord $c): array => ConsentPresenter::summary($c))->values()]);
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
