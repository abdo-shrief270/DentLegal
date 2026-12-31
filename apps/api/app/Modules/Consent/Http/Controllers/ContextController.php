<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Http\Resources\ClinicResource;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Consent\Models\StaffGrant;
use App\Modules\Consent\Support\ConsentCaller;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;

/**
 * GET /dc/me/context: the clinics the caller works in and, per clinic, the doctors they may act for, so the app can
 * set X-Clinic-Id and X-Doctor-Id. A doctor acts for themselves where their membership lets them act as a doctor; an
 * employee for each doctor whose grant is in force and who still acts as a doctor there. `dc.scope:none`.
 */
final class ContextController
{
    public function show(Request $request): JsonResponse
    {
        $caller = ConsentCaller::from($request);
        $user = $caller->user;
        $memberships = ! $user->isActive() ? collect() : ClinicMembership::query()->with('clinic.activeLogo')
            ->where('user_id', $user->id)->where('status', MembershipStatus::Active->value)->orderBy('created_at')->get();
        $all = array_map(fn (StaffPermission $p): string => $p->value, StaffPermission::cases());

        $clinics = $memberships->map(function (ClinicMembership $m) use ($caller, $user, $all, $request): array {
            if ($caller->isDoctor()) {
                $doctors = $m->role->actsAsDoctor() ? [['id' => $user->id, 'name' => $user->name, 'permissions' => $all]] : [];
            } else {
                $doctors = $this->grantedDoctors($m);
            }

            return ['clinic' => (new ClinicResource($m->clinic, $m->role))->resolve($request), 'doctors' => $doctors];
        })->values()->all();

        return response()->json(['data' => ['role' => $caller->role->value, 'clinics' => $clinics]]);
    }

    /** @return list<array{id: string, name: string|null, permissions: list<string>}> */
    private function grantedDoctors(ClinicMembership $staff): array
    {
        $acting = ClinicMembership::query()->where('clinic_id', $staff->clinic_id)->where('status', MembershipStatus::Active->value)
            ->get()->filter(fn (ClinicMembership $m): bool => $m->role->actsAsDoctor())->pluck('user_id')->all();
        $grants = StaffGrant::query()->with('doctor')->where('clinic_id', $staff->clinic_id)->where('staff_user_id', $staff->user_id)
            ->whereNull('revoked_at')->whereIn('doctor_user_id', $acting)->orderBy('created_at')->get();

        return $grants->map(fn (StaffGrant $g): array => [
            'id' => $g->doctor_user_id,
            'name' => $g->doctor->name,
            'permissions' => array_map(fn (StaffPermission $p): string => $p->value, $g->grantedPermissions()),
        ])->values()->all();
    }
}
