<?php

declare(strict_types=1);

namespace App\Modules\Consent\Http\Controllers;

use App\Modules\Consent\Actions\ClinicMembers;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Http\Resources\MemberResource;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Consent\Support\ClinicAccess;
use App\Modules\Consent\Support\ConsentCaller;
use App\Modules\Consent\Support\ValidationMessages;
use App\Support\Api\FieldErrors;
use App\Support\Phone;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Validation\Rule;

/** Members and staff access codes (docs/dental-consent-api.md §2). Access is checked before the body is read. */
final class MemberController
{
    public function __construct(private readonly ClinicMembers $members) {}

    public function index(Request $request, string $clinic): JsonResponse
    {
        $membership = ClinicAccess::oneOf(ConsentCaller::from($request)->user, $clinic, MembershipRole::Owner, MembershipRole::Admin, MembershipRole::Doctor);
        $members = ClinicMembership::query()->with('user')->where('clinic_id', $membership->clinic_id)->orderBy('created_at')->orderBy('id')->get();

        return response()->json(['data' => MemberResource::collection($members)->resolve($request)]);
    }

    public function store(Request $request, string $clinic): JsonResponse
    {
        $by = ClinicAccess::manager(ConsentCaller::from($request)->user, $clinic);
        $role = MembershipRole::from((string) $request->validate([
            'role' => ['required', Rule::in([MembershipRole::Doctor->value, MembershipRole::Admin->value, MembershipRole::Staff->value])],
        ], ValidationMessages::with())['role']);

        if ($role !== MembershipRole::Staff) {
            $data = $request->validate(['login' => ['required', 'string', 'max:255']], ValidationMessages::with());
            $member = $this->members->addDoctor($by, (string) $data['login'], $role);

            return (new MemberResource($member->load('user')))->response()->setStatusCode(201);
        }

        $data = $request->validate(['name' => ['required', 'string', 'min:2', 'max:120'], 'phone' => ['required', 'string', 'max:20']], ValidationMessages::with());
        $phone = Phone::normalizeSaudiMobile((string) $data['phone']) ?? FieldErrors::fail('phone', 'invalid', 'رقم الجوال غير صحيح.');
        $result = $this->members->inviteStaff($by, (string) $data['name'], $phone);

        return response()->json([
            'data' => (new MemberResource($result['membership']->load('user')))->resolve($request),
            'access_code' => $result['code'],
            'access_code_expires_at' => $result['expires_at']->toIso8601ZuluString(),
        ], 201);
    }

    public function update(Request $request, string $clinic, string $member): JsonResponse
    {
        $by = ClinicAccess::manager(ConsentCaller::from($request)->user, $clinic);
        $target = ClinicAccess::member($by->clinic, $member);
        $data = $request->validate([
            'role' => ['sometimes', Rule::enum(MembershipRole::class)],
            'status' => ['sometimes', Rule::in([MembershipStatus::Active->value, MembershipStatus::Suspended->value])],
        ], ValidationMessages::with());
        $changes = array_filter([
            'role' => isset($data['role']) ? MembershipRole::from((string) $data['role']) : null,
            'status' => isset($data['status']) ? MembershipStatus::from((string) $data['status']) : null,
        ]);

        return (new MemberResource($this->members->update($by, $target, $changes)))->response();
    }

    public function destroy(Request $request, string $clinic, string $member): Response
    {
        $by = ClinicAccess::manager(ConsentCaller::from($request)->user, $clinic);
        $this->members->remove($by, ClinicAccess::member($by->clinic, $member));

        return response()->noContent();
    }

    public function accessCode(Request $request, string $clinic, string $member): JsonResponse
    {
        $by = ClinicAccess::manager(ConsentCaller::from($request)->user, $clinic);
        $result = $this->members->reissueCode($by, ClinicAccess::member($by->clinic, $member));

        return response()->json(['data' => ['access_code' => $result['code'], 'expires_at' => $result['expires_at']->toIso8601ZuluString()]]);
    }
}
