<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Http\Requests\StoreClinicRequest;
use App\Modules\Consent\Http\Requests\UpdateClinicRequest;
use App\Modules\Consent\Http\Resources\ClinicResource;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Consent\Support\ClinicAccess;
use App\Modules\Consent\Support\ConsentCaller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;

/** Clinics (docs/dental-consent-api.md §1). Doctors create their own; the creator becomes the owner. */
final class ClinicController
{
    public function __construct(private readonly AuditLogger $audit) {}

    /** Every clinic where the caller has an active membership. */
    public function index(Request $request): JsonResponse
    {
        $user = ConsentCaller::from($request)->user;
        if (! $user->isActive()) {
            return response()->json(['data' => []]);
        }
        $memberships = ClinicMembership::query()->with('clinic.activeLogo')->where('user_id', $user->id)
            ->where('status', MembershipStatus::Active->value)->orderBy('created_at')->get();

        return response()->json(['data' => $memberships->map(
            fn (ClinicMembership $m): ClinicResource => new ClinicResource($m->clinic, $m->role),
        )->all()]);
    }

    public function store(StoreClinicRequest $request): JsonResponse
    {
        $caller = ConsentCaller::from($request);
        /** @var array<string, string|null> $data */
        $data = $request->validated();

        $clinic = DB::transaction(function () use ($caller, $data): Clinic {
            $clinic = Clinic::query()->create([...$data, 'created_by' => $caller->user->id]);
            $membership = ClinicMembership::query()->create([
                'clinic_id' => $clinic->id, 'user_id' => $caller->user->id, 'role' => MembershipRole::Owner, 'status' => MembershipStatus::Active,
            ]);
            $this->audit->record('dc.clinic.created', $caller->user, $clinic, ['membership_id' => $membership->id]);

            return $clinic;
        });

        return (new ClinicResource($clinic->refresh()->load('activeLogo'), MembershipRole::Owner))->response()->setStatusCode(201);
    }

    public function show(Request $request, string $clinic): JsonResponse
    {
        $membership = ClinicAccess::membership(ConsentCaller::from($request)->user, $clinic);

        return (new ClinicResource($membership->clinic->load('activeLogo'), $membership->role))->response();
    }

    public function update(UpdateClinicRequest $request): JsonResponse
    {
        $user = ConsentCaller::from($request)->user;
        $membership = $request->membership;
        $model = $membership->clinic;
        $model->fill($request->validated());
        $changed = array_keys($model->getDirty());
        if ($changed !== []) {
            $model->save();
            $this->audit->record('dc.clinic.updated', $user, $model, ['fields' => $changed]);
        }

        return (new ClinicResource($model->load('activeLogo'), $membership->role))->response();
    }
}
