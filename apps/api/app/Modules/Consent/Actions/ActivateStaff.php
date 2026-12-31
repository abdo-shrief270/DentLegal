<?php

declare(strict_types=1);

namespace App\Modules\Consent\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Consent\Models\ClinicStaffInvite;
use App\Modules\Consent\Support\StaffAccessCode;
use App\Modules\Consent\Support\TokenAbility;
use App\Modules\Identity\Actions\IssueDentistToken;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;

/**
 * POST /dc/staff/activate (docs/dental-consent-api.md §2): phone + the clinic's access code + a password → a
 * `clinic_staff` token. The code is used once; a pending membership becomes active.
 *
 * - A new employee (account still `invited`) sets their password here.
 * - An employee of this clinic only (a forgotten password, a new code) gets the new password and every other device
 *   is signed out, as the dentist reset does.
 * - An employee who also works in another clinic must give their current password: one clinic's code never takes
 *   over an account another clinic relies on.
 *
 * Every failure is the same `access_code_invalid`, and counts against the phone number's hourly limit.
 */
final class ActivateStaff
{
    public function __construct(private readonly AuditLogger $audit, private readonly IssueDentistToken $issue) {}

    /**
     * @param  array{platform: string, name?: string|null, app_version?: string|null}  $device
     * @return array{token: string, user: User}
     */
    public function __invoke(string $phone, string $code, string $password, array $device): array
    {
        $key = 'dc-staff-activate:'.$phone;
        if (RateLimiter::tooManyAttempts($key, (int) config('dentlegal.auth.activate_per_phone_per_hour'))) {
            throw ApiException::rateLimited(RateLimiter::availableIn($key));
        }

        $result = DB::transaction(function () use ($phone, $code, $password, $device): ?array {
            $user = User::query()->where('phone_e164', $phone)->first();
            /** @var ClinicStaffInvite|null $invite */
            $invite = $user === null ? null : ClinicStaffInvite::query()->open()->where('code_hash', StaffAccessCode::hashFor($phone, $code))
                ->whereHas('membership', fn ($q) => $q->where('user_id', $user->id))->lockForUpdate()->first();
            if ($user === null || $invite === null || ! $user->hasRole(Role::ClinicStaff->value) || $user->hasRole(Role::Dentist->value)
                || ! in_array($user->status, [UserStatus::Invited, UserStatus::Active], true)) {
                return null;
            }
            /** @var ClinicMembership $membership */
            $membership = ClinicMembership::query()->whereKey($invite->membership_id)->lockForUpdate()->firstOrFail();
            if ($membership->status === MembershipStatus::Suspended) {
                return null;
            }

            if ($user->status === UserStatus::Invited) {
                $user->forceFill(['password' => $password, 'status' => UserStatus::Active])->save();
            } elseif (ClinicMembership::query()->where('user_id', $user->id)->where('clinic_id', '<>', $membership->clinic_id)->exists()) {
                if ($user->password === null || ! Hash::check($password, $user->password)) {
                    return null;
                }
            } else {
                $user->forceFill(['password' => $password])->save();
                $user->tokens()->delete();
                $user->devices()->delete();
                $this->audit->record('auth.password_reset', $user, $membership, ['clinic_id' => $membership->clinic_id]);
            }

            $invite->forceFill(['used_at' => now()])->save();
            if ($membership->status === MembershipStatus::Pending) {
                $membership->forceFill(['status' => MembershipStatus::Active])->save();
            }
            $this->audit->record('dc.staff.activated', $user, $membership, ['clinic_id' => $membership->clinic_id]);

            return ['token' => ($this->issue)($user, $device, [TokenAbility::CLINIC_STAFF]), 'user' => $user];
        });

        if ($result === null) {
            RateLimiter::hit($key, 3600);
            $this->audit->record('dc.staff.activation_failed', null, null, []);

            throw new ApiException(422, 'access_code_invalid', 'رمز الدخول غير صحيح أو سبق استخدامه أو انتهت صلاحيته. اطلب رمزًا جديدًا من العيادة.');
        }
        RateLimiter::clear($key);

        return $result;
    }
}
