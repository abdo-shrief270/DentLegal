<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Middleware;

use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Consent\Models\StaffGrant;
use App\Modules\Consent\Support\ConsentCaller;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Consent\Support\TokenAbility;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use Closure;
use Illuminate\Http\Request;
use Illuminate\Support\Str;
use Symfony\Component\HttpFoundation\Response;

/**
 * `dc.scope`: resolves the caller into a ConsentScope (DENTAL_CONSENT_PLAN.md §3.3).
 *
 * A doctor acts for themselves; `X-Clinic-Id` is optional unless the route asks for it (`dc.scope:clinic`) and must
 * name a clinic where they are an active owner or doctor. A clinic employee always works for one doctor in one
 * clinic: `X-Clinic-Id` and `X-Doctor-Id` are both needed, with an active membership and a grant from that doctor
 * that is still in force. The employee's permissions are the grant's, and never reach beyond what the doctor may do
 * in that clinic.
 *
 * `dc.scope:none` is the opt-out for routes that are not about one doctor's work (clinic management, the caller's
 * context): only the token and role are checked and the headers are ignored. A doctor still gets their own scope
 * (no clinic), so `dc.entitled` works; an employee gets none, so a route that needs a doctor can't be reached.
 * Either way the ConsentCaller is attached.
 */
final class ResolveConsentScope
{
    public const CLINIC_HEADER = 'X-Clinic-Id';

    public const DOCTOR_HEADER = 'X-Doctor-Id';

    public function handle(Request $request, Closure $next, string ...$needs): Response
    {
        $user = $request->user();
        if (! $user instanceof User) {
            throw ApiException::forbidden();
        }

        $role = $this->actingRole($user);
        (new ConsentCaller($user, $role))->attachTo($request);

        if (in_array('none', $needs, true)) {
            if ($role === Role::Dentist) {
                $this->forDoctor($user, null, false)->attachTo($request);
            }

            return $next($request);
        }

        $scope = match ($role) {
            Role::Dentist => $this->forDoctor($user, $this->uuidHeader($request, self::CLINIC_HEADER), in_array('clinic', $needs, true)),
            default => $this->forStaff($user, $this->uuidHeader($request, self::CLINIC_HEADER), $this->uuidHeader($request, self::DOCTOR_HEADER)),
        };
        $scope->attachTo($request);

        return $next($request);
    }

    /** The role must match the token: a doctor token for a doctor, an employee token for an employee. */
    private function actingRole(User $user): Role
    {
        if ($user->hasRole(Role::Dentist->value) && $user->tokenCan(TokenAbility::DENTIST)) {
            return Role::Dentist;
        }
        if ($user->hasRole(Role::ClinicStaff->value) && $user->tokenCan(TokenAbility::CLINIC_STAFF)) {
            return Role::ClinicStaff;
        }

        throw ApiException::forbidden();
    }

    private function forDoctor(User $user, ?string $clinicId, bool $clinicNeeded): ConsentScope
    {
        if ($clinicId === null && $clinicNeeded) {
            throw self::membershipRequired();
        }
        if ($clinicId !== null && ! $this->membership($clinicId, $user->id)?->role->actsAsDoctor()) {
            throw self::membershipRequired();
        }

        return new ConsentScope($user, Role::Dentist, $user->id, $clinicId, StaffPermission::cases());
    }

    private function forStaff(User $user, ?string $clinicId, ?string $doctorId): ConsentScope
    {
        if ($clinicId === null || $this->membership($clinicId, $user->id) === null) {
            throw self::membershipRequired();
        }
        $grant = $doctorId === null ? null : StaffGrant::query()
            ->where('clinic_id', $clinicId)->where('staff_user_id', $user->id)->where('doctor_user_id', $doctorId)
            ->whereNull('revoked_at')->first();
        // A grant is worth what its doctor may do in the clinic: nothing once the doctor's membership is gone.
        if ($grant === null || ! $this->membership($clinicId, $grant->doctor_user_id)?->role->actsAsDoctor()) {
            throw ApiException::forbidden('grant_required', 'لم يمنحك هذا الطبيب صلاحية العمل على إقراراته في هذه العيادة.');
        }

        return new ConsentScope($user, Role::ClinicStaff, $grant->doctor_user_id, $clinicId, $grant->grantedPermissions());
    }

    private function membership(string $clinicId, string $userId): ?ClinicMembership
    {
        return ClinicMembership::query()->where('clinic_id', $clinicId)->where('user_id', $userId)
            ->where('status', MembershipStatus::Active->value)->first();
    }

    /** A header that isn't a UUID is treated as absent, so it can never reach a query. */
    private function uuidHeader(Request $request, string $name): ?string
    {
        $value = $request->header($name);

        return is_string($value) && Str::isUuid($value) ? strtolower($value) : null;
    }

    private static function membershipRequired(): ApiException
    {
        return ApiException::forbidden('clinic_membership_required', 'اختر عيادة أنت عضو فعّال فيها.');
    }
}
