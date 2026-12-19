<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Http\Resources\GrantResource;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Consent\Models\StaffGrant;
use App\Modules\Consent\Support\ClinicAccess;
use App\Modules\Consent\Support\ConsentCaller;
use App\Modules\Consent\Support\ValidationMessages;
use App\Support\Api\FieldErrors;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Validation\Rule;
use Symfony\Component\HttpFoundation\Response;

/**
 * Staff grants (docs/dental-consent-api.md §2): what a doctor lets one employee do with the doctor's work in this
 * clinic. A doctor manages grants on themselves; the owner and admins manage any doctor's. Employees never do.
 */
final class GrantController
{
    private const ROLES = [MembershipRole::Owner, MembershipRole::Admin, MembershipRole::Doctor];

    public function __construct(private readonly AuditLogger $audit) {}

    public function index(Request $request, string $clinic): JsonResponse
    {
        $membership = ClinicAccess::oneOf(ConsentCaller::from($request)->user, $clinic, ...self::ROLES);
        $grants = StaffGrant::query()->where('clinic_id', $membership->clinic_id)->whereNull('revoked_at')
            ->when(! $membership->role->managesClinic(), fn ($q) => $q->where('doctor_user_id', $membership->user_id))
            ->orderBy('created_at')->orderBy('id')->get();

        return response()->json(['data' => GrantResource::collection($grants)->resolve($request)]);
    }

    public function put(Request $request, string $clinic): Response
    {
        $by = ClinicAccess::oneOf(ConsentCaller::from($request)->user, $clinic, ...self::ROLES);
        $data = $request->validate([
            'doctor_user_id' => ['required', 'uuid'],
            'staff_user_id' => ['required', 'uuid', 'different:doctor_user_id'],
            'permissions' => ['present', 'array', 'max:'.count(StaffPermission::cases())],
            'permissions.*' => ['distinct', Rule::enum(StaffPermission::class)],
        ], ValidationMessages::with());
        $doctorId = strtolower((string) $data['doctor_user_id']);
        $staffId = strtolower((string) $data['staff_user_id']);
        /** @var list<string> $permissions */
        $permissions = array_values($data['permissions']);
        if (! $by->role->managesClinic() && $doctorId !== $by->user_id) {
            throw ClinicAccess::roleRequired();
        }

        return DB::transaction(function () use ($request, $by, $doctorId, $staffId, $permissions): Response {
            $grant = StaffGrant::query()->where('clinic_id', $by->clinic_id)->where('doctor_user_id', $doctorId)
                ->where('staff_user_id', $staffId)->whereNull('revoked_at')->lockForUpdate()->first();

            if ($permissions === []) {
                if ($grant !== null) {
                    $grant->forceFill(['revoked_at' => now()])->save();
                    $this->audit->record('dc.grant.revoked', $by->user, $grant, ['clinic_id' => $by->clinic_id, 'doctor_user_id' => $doctorId, 'staff_user_id' => $staffId]);
                }

                return response()->noContent();
            }

            $this->assertParties($by->clinic_id, $doctorId, $staffId);
            $action = $grant === null ? 'dc.grant.created' : 'dc.grant.updated';
            $grant ??= new StaffGrant(['clinic_id' => $by->clinic_id, 'doctor_user_id' => $doctorId, 'staff_user_id' => $staffId]);
            $grant->fill(['permissions' => $permissions, 'granted_by' => $by->user_id])->save();
            $this->audit->record($action, $by->user, $grant, [
                'clinic_id' => $by->clinic_id, 'doctor_user_id' => $doctorId, 'staff_user_id' => $staffId, 'permissions' => $permissions,
            ]);

            // PUT replaces the grant whether or not one existed: always 200.
            return (new GrantResource($grant->refresh()))->toResponse($request)->setStatusCode(200);
        });
    }

    /** The doctor must be able to act as a doctor here, and the employee must be one of this clinic's staff. */
    private function assertParties(string $clinicId, string $doctorId, string $staffId): void
    {
        $doctor = ClinicMembership::query()->where('clinic_id', $clinicId)->where('user_id', $doctorId)
            ->where('status', MembershipStatus::Active->value)->first();
        if ($doctor === null || ! $doctor->role->actsAsDoctor()) {
            FieldErrors::fail('doctor_user_id', 'not_a_clinic_doctor', 'هذا الطبيب ليس طبيبًا فعّالًا في العيادة.');
        }
        $staff = ClinicMembership::query()->where('clinic_id', $clinicId)->where('user_id', $staffId)
            ->where('role', MembershipRole::Staff->value)->exists();
        if (! $staff) {
            FieldErrors::fail('staff_user_id', 'not_clinic_staff', 'هذا الشخص ليس موظفًا في العيادة.');
        }
    }
}
