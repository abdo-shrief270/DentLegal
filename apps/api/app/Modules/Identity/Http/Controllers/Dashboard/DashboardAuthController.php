<?php

declare(strict_types=1);

namespace App\Modules\Identity\Http\Controllers\Dashboard;

use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Models\Invitation;
use App\Modules\Identity\Models\User;
use App\Modules\Identity\TwoFactor\TwoFactor;
use App\Modules\Security\AccountLockout;
use App\Modules\Security\NewDeviceCheck;
use App\Modules\Security\SecurityMonitor;
use App\Support\Api\ApiException;
use Illuminate\Http\JsonResponse;
use Illuminate\Http\Request;
use Illuminate\Http\Response;
use Illuminate\Support\Facades\Auth;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Validation\Rules\Password;

/**
 * Dashboard sign-in for lawyers and admins (PROJECT1_PLAN.md §4.2, S5.7): Sanctum SPA cookie session, email +
 * password, then a TOTP code. Two-factor is mandatory: a user without it is signed in only far enough to enrol, and
 * `two_factor` middleware keeps every lawyer and admin route closed until a code has been checked in this session.
 */
final class DashboardAuthController
{
    public const PENDING = 'login.pending_id';

    public const PENDING_AT = 'login.pending_at';

    public const PASSED = 'two_factor.passed_at';

    private const PENDING_TTL = 300;

    public function __construct(
        private readonly TwoFactor $twoFactor,
        private readonly AuditLogger $audit,
        private readonly AccountLockout $lockout,
        private readonly SecurityMonitor $monitor,
        private readonly NewDeviceCheck $newDevice,
    ) {}

    public function login(Request $request): JsonResponse
    {
        $data = $request->validate(['email' => ['required', 'email', 'max:255'], 'password' => ['required', 'string', 'max:255']]);
        // Per-account lock-out with backoff (Security module), before the password check.
        $this->lockout->ensureNotLocked(self::lockKey($data['email']));
        $user = User::query()->where('email', mb_strtolower($data['email']))->first();
        $allowed = $user !== null && $user->status === UserStatus::Active && $user->hasAnyRole([Role::Lawyer->value, ...Role::adminValues()]);
        // Hash::check runs even for unknown emails, so timing doesn't tell which emails exist.
        $passwordOk = Hash::check($data['password'], $user->password ?? '$2y$12$'.str_repeat('a', 53));
        if (! $allowed || ! $passwordOk) {
            if ($user !== null) {
                $this->audit->record('dashboard.login_failed', $user, $user);
            }
            $this->monitor->loginFailed('portal');
            $locked = $this->lockout->failed(self::lockKey($data['email']), 'portal', $user?->id);
            if ($locked !== null) {
                throw AccountLockout::lockedException($locked);
            }
            throw new ApiException(422, 'invalid_credentials', 'البريد الإلكتروني أو كلمة المرور غير صحيحة.');
        }

        $request->session()->regenerate();
        if ($user->two_factor_confirmed_at === null) {
            Auth::guard('web')->login($user);

            return response()->json(['data' => ['two_factor_required' => false, 'enrolment_required' => true]]);
        }
        $request->session()->put([self::PENDING => $user->id, self::PENDING_AT => now()->getTimestamp()]);

        return response()->json(['data' => ['two_factor_required' => true, 'enrolment_required' => false]]);
    }

    public function challenge(Request $request): JsonResponse
    {
        $data = $request->validate(['code' => ['nullable', 'string', 'max:10'], 'recovery_code' => ['nullable', 'string', 'max:30']]);
        $id = $request->session()->get(self::PENDING);
        $at = (int) $request->session()->get(self::PENDING_AT, 0);
        $user = is_string($id) && now()->getTimestamp() - $at <= self::PENDING_TTL ? User::query()->find($id) : null;
        if ($user === null || $user->status !== UserStatus::Active) {
            $request->session()->forget([self::PENDING, self::PENDING_AT]);
            throw new ApiException(401, 'login_expired', 'انتهت مهلة تسجيل الدخول. ابدأ من جديد.');
        }

        // Wrong codes count towards the same lock-out as wrong passwords: the password was right, so they matter more.
        $this->lockout->ensureNotLocked(self::lockKey((string) $user->email));
        try {
            $this->twoFactor->check($user, $data['code'] ?? null, $data['recovery_code'] ?? null);
        } catch (ApiException $e) {
            $this->twoFactorFailed($user, $e);
        }
        $this->lockout->succeeded(self::lockKey((string) $user->email));

        $request->session()->forget([self::PENDING, self::PENDING_AT]);
        $request->session()->regenerate();
        Auth::guard('web')->login($user);
        $request->session()->put(self::PASSED, now()->getTimestamp());
        $user->forceFill(['last_login_at' => now()])->save();
        // Before this sign-in is audited: the check compares with the earlier ones.
        $this->newDevice->check($user, (string) $request->userAgent());
        $this->audit->record('dashboard.login', $user, $user);

        return response()->json(['data' => $this->present($user, $request)]);
    }

    /** Enrolment step 1 (signed in, not yet enrolled): secret + otpauth URI for the QR, and the recovery codes once. */
    public function enable(Request $request): JsonResponse
    {
        return response()->json(['data' => $this->twoFactor->begin($this->current($request))]);
    }

    /** Enrolment step 2: a code from the app turns two-factor on and counts as passed for this session. */
    public function confirm(Request $request): JsonResponse
    {
        $data = $request->validate(['code' => ['required', 'string', 'max:10']]);
        $user = $this->current($request);
        try {
            $this->twoFactor->confirm($user, $data['code']);
        } catch (ApiException $e) {
            if ($e->errorCode === 'invalid_code') {
                $this->monitor->twoFactorFailed($user->id);
            }
            throw $e;
        }
        $request->session()->regenerate();
        $request->session()->put(self::PASSED, now()->getTimestamp());
        $user->forceFill(['last_login_at' => now()])->save();

        return response()->json(['data' => $this->present($user, $request)]);
    }

    /** Records a wrong code (security event threshold, account lock-out) and rethrows; a lock answers 429 instead. */
    private function twoFactorFailed(User $user, ApiException $e): never
    {
        if ($e->errorCode === 'invalid_code') {
            $this->monitor->twoFactorFailed($user->id);
            $locked = $this->lockout->failed(self::lockKey((string) $user->email), 'portal', $user->id);
            if ($locked !== null) {
                throw AccountLockout::lockedException($locked);
            }
        }
        throw $e;
    }

    private static function lockKey(string $email): string
    {
        return 'portal:'.mb_strtolower(trim($email));
    }

    private function current(Request $request): User
    {
        /** @var User $user */
        $user = $request->user();

        return $user;
    }

    public function show(Request $request): JsonResponse
    {
        return response()->json(['data' => $this->present($this->current($request), $request)]);
    }

    public function logout(Request $request): Response
    {
        Auth::guard('web')->logout();
        $request->session()->invalidate();
        $request->session()->regenerateToken();

        return response()->noContent();
    }

    /** «تعيين كلمة المرور»: shows who the link is for. */
    public function invitation(string $token): JsonResponse
    {
        $invitation = $this->openInvitation($token);

        $role = $invitation->role;

        return response()->json(['data' => [
            'name' => $invitation->name, 'email' => $invitation->email, 'role' => $role->isAdmin() ? 'admin' : $role->value,
            'admin_role' => $role->isAdmin() ? $role->value : null, 'admin_role_label' => $role->isAdmin() ? $role->label() : null,
        ]]);
    }

    /** Sets the password from an invite link, signs the user in for enrolment and starts it (QR + recovery codes). */
    public function acceptInvitation(Request $request, string $token): JsonResponse
    {
        $data = $request->validate(['password' => ['required', 'string', 'max:255', Password::min(10)->letters()->numbers()]]); // the rule shown on «تعيين كلمة المرور»

        $user = DB::transaction(function () use ($token, $data): User {
            $invitation = $this->openInvitation($token, lock: true);
            $email = mb_strtolower((string) $invitation->email);
            if (User::query()->withTrashed()->where('email', $email)->exists()) {
                throw new ApiException(409, 'account_exists', 'يوجد حساب بهذا البريد. سجّل الدخول أو تواصل مع الإدارة.');
            }
            $user = User::query()->create(['name' => $invitation->name, 'email' => $email, 'password' => $data['password'], 'status' => UserStatus::Active]);
            $user->assignRole($invitation->role->value);
            if ($invitation->role === Role::Lawyer) {
                $user->lawyerProfile()->create(['license_no' => (string) ($invitation->meta['license_no'] ?? ''), 'firm_name' => $invitation->meta['firm_name'] ?? null]);
            }
            $invitation->forceFill(['accepted_at' => now()])->save();
            $this->audit->record('invitation.accepted', $user, $invitation, ['role' => $invitation->role->value]);

            return $user;
        });

        $request->session()->regenerate();
        Auth::guard('web')->login($user);

        return response()->json(['data' => $this->twoFactor->begin($user)], 201);
    }

    private function openInvitation(string $token, bool $lock = false): Invitation
    {
        $query = Invitation::query()->open()->where('token_hash', hash('sha256', $token))
            ->whereIn('role', [Role::Lawyer->value, ...Role::adminValues()])->whereNotNull('email');
        $invitation = ($lock ? $query->lockForUpdate() : $query)->first();
        if ($invitation === null) {
            throw new ApiException(404, 'invitation_invalid', 'رابط الدعوة غير صالح أو منتهي الصلاحية.');
        }

        return $invitation;
    }

    /**
     * `role` stays `admin` for every admin role (the portal area); `admin_role` and `permissions` decide which admin
     * pages the dashboard shows. The API checks the same permissions on every route.
     *
     * @return array<string, mixed>
     */
    private function present(User $user, Request $request): array
    {
        $adminRole = $user->adminRole();

        return [
            'id' => $user->id,
            'name' => $user->name,
            'email' => $user->email,
            'role' => $adminRole !== null ? 'admin' : 'lawyer',
            'admin_role' => $adminRole?->value,
            'admin_role_label' => $adminRole?->label(),
            'permissions' => $user->adminPermissions(),
            'two_factor' => [
                'enabled' => $user->two_factor_confirmed_at !== null,
                'passed' => $request->session()->has(self::PASSED),
            ],
        ];
    }
}
