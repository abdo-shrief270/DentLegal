<?php

declare(strict_types=1);

namespace App\Modules\Admin\Http\Controllers;

use App\Modules\Admin\Actions\ChangeAdminRole;
use App\Modules\Admin\Actions\InviteUser;
use App\Modules\Admin\Actions\ResendInvitation;
use App\Modules\Admin\Actions\SetUserActive;
use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Enums\AdminPermission;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\Invitation;
use App\Modules\Identity\Models\User;
use App\Modules\Identity\Support\AdminAccess;
use App\Support\Api\ApiException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Validation\Rule;

/**
 * «المشرفون والصلاحيات» (docs/admin-guide-ar.md): the admin accounts, their roles and open admin invitations.
 * Behind `admin.team.manage` (super admins). The rules (not yourself, never the last super admin, audit, sign-out on
 * downgrade) live in the actions, so they hold for every caller.
 */
final class AdminTeamController
{
    public function index(Request $request): JsonResponse
    {
        $me = $this->actor($request);
        $users = User::query()->role(Role::adminValues())->with('roles')->orderBy('name')->limit(500)->get();
        $invites = Invitation::query()->whereIn('role', Role::adminValues())->whereNull('accepted_at')->whereNull('revoked_at')->orderByDesc('created_at')->get();

        return response()->json(['data' => [
            'members' => [
                ...$invites->map(fn (Invitation $i): array => self::inviteRow($i))->all(),
                ...$users->map(fn (User $u): array => self::memberRow($u, $me))->all(),
            ],
            'roles' => array_map(fn (Role $r): array => [
                'value' => $r->value, 'label' => $r->label(),
                'permissions' => array_map(fn (string $p): array => ['value' => $p, 'label' => AdminPermission::from($p)->label()], AdminAccess::permissionsOf($r)),
            ], Role::adminRoles()),
        ]]);
    }

    public function invite(Request $request, InviteUser $invite): JsonResponse
    {
        $data = $request->validate([
            'name' => ['required', 'string', 'min:3', 'max:120'],
            'email' => ['required', 'email', 'max:255'],
            'role' => ['required', Rule::in(Role::adminValues())],
        ]);
        $issued = $invite->admin($this->actor($request), $data['name'], $data['email'], Role::from($data['role']));

        return response()->json(['data' => [...self::inviteRow($issued->invitation), ...$issued->delivery()]], 201);
    }

    public function resendInvite(Request $request, string $id, ResendInvitation $resend): JsonResponse
    {
        $invitation = $this->adminInvitation($id);
        $issued = $resend($this->actor($request), $invitation);

        return response()->json(['data' => ['id' => $invitation->id, 'expires_at' => $invitation->expires_at->toIso8601ZuluString(), ...$issued->delivery()]]);
    }

    public function revokeInvite(Request $request, string $id, AuditLogger $audit): JsonResponse
    {
        $invitation = $this->adminInvitation($id);
        if ($invitation->accepted_at === null && $invitation->revoked_at === null) {
            $invitation->forceFill(['revoked_at' => now()])->save();
            $audit->record('invitation.revoked', $this->actor($request), $invitation, ['role' => $invitation->role->value]);
        }

        return response()->json(['data' => ['id' => $invitation->id, 'status' => 'revoked']]);
    }

    public function changeRole(Request $request, User $user, ChangeAdminRole $change): JsonResponse
    {
        $data = $request->validate(['role' => ['required', Rule::in(Role::adminValues())]]);
        $this->assertAdmin($user);
        $change($this->actor($request), $user, Role::from($data['role']));

        return response()->json(['data' => self::memberRow($user->refresh()->load('roles'), $this->actor($request))]);
    }

    public function disable(Request $request, User $user, SetUserActive $set): JsonResponse
    {
        $this->assertAdmin($user);
        $set($this->actor($request), $user, false);

        return response()->json(['data' => self::memberRow($user, $this->actor($request))]);
    }

    public function enable(Request $request, User $user, SetUserActive $set): JsonResponse
    {
        $this->assertAdmin($user);
        $set($this->actor($request), $user, true);

        return response()->json(['data' => self::memberRow($user, $this->actor($request))]);
    }

    private function assertAdmin(User $user): void
    {
        if (! $user->isAdmin()) {
            throw new ApiException(404, 'not_found', 'العنصر المطلوب غير موجود.');
        }
    }

    private function adminInvitation(string $id): Invitation
    {
        return Invitation::query()->whereKey($id)->whereIn('role', Role::adminValues())->firstOrFail();
    }

    /** @return array<string, mixed> */
    private static function memberRow(User $u, User $me): array
    {
        $role = $u->adminRole();

        return [
            'id' => $u->id, 'name' => $u->name, 'email' => $u->email, 'role' => $role?->value, 'role_label' => $role?->label(),
            'status' => $u->status->value, 'two_factor_enabled' => $u->two_factor_confirmed_at !== null,
            'last_login_at' => $u->last_login_at?->toIso8601ZuluString(), 'is_self' => $u->id === $me->id, 'invite_expired' => false,
        ];
    }

    /** @return array<string, mixed> */
    private static function inviteRow(Invitation $i): array
    {
        return [
            'id' => $i->id, 'name' => $i->name, 'email' => $i->email, 'role' => $i->role->value, 'role_label' => $i->role->label(),
            'status' => 'invited', 'two_factor_enabled' => false, 'last_login_at' => null, 'is_self' => false,
            'invite_expired' => $i->expires_at->isPast(),
        ];
    }

    private function actor(Request $request): User
    {
        /** @var User $user */
        $user = $request->user();

        return $user;
    }
}
