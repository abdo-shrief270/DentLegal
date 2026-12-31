<?php

declare(strict_types=1);

namespace App\Modules\Identity\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Models\Invitation;
use App\Modules\Identity\Models\User;
use App\Modules\Identity\Support\ActivationCode;
use App\Modules\Security\SecurityMonitor;
use App\Support\Api\ApiException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\RateLimiter;

/**
 * POST /auth/activate: phone number + the code the admin sent + a new password. For an invited dentist it creates the
 * account; for an existing one (the admin issued a new code after a forgotten password) it sets the new password
 * and signs out every other device. Either way the code is used up and this device is signed in.
 */
final class ActivateDentist
{
    public function __construct(private readonly AuditLogger $audit, private readonly IssueDentistToken $issue, private readonly SecurityMonitor $monitor) {}

    /**
     * @param  array{platform: string, name?: string|null, app_version?: string|null}  $device
     * @return array{token: string, user: User}
     */
    public function __invoke(string $phone, string $code, string $password, array $device): array
    {
        $key = 'activate:'.$phone;
        if (RateLimiter::tooManyAttempts($key, (int) config('dentlegal.auth.activate_per_phone_per_hour'))) {
            throw ApiException::rateLimited(RateLimiter::availableIn($key));
        }

        $result = DB::transaction(function () use ($phone, $code, $password, $device): ?array {
            /** @var Invitation|null $invitation */
            $invitation = Invitation::query()->open()->where('role', Role::Dentist->value)->where('phone_e164', $phone)
                ->where('token_hash', ActivationCode::hashFor($phone, $code))->lockForUpdate()->first();
            if ($invitation === null) {
                return null;
            }

            $user = User::query()->withTrashed()->where('phone_e164', $phone)->first();
            if ($user !== null) {
                if ($user->trashed() || $user->status !== UserStatus::Active || ! $user->hasRole(Role::Dentist->value)) {
                    throw ApiException::forbidden('account_disabled', 'تم إيقاف هذا الحساب. تواصل مع إدارة المنصة.');
                }
                $user->forceFill(['password' => $password])->save();
                $user->tokens()->delete();
                $user->devices()->delete();
                $this->audit->record('auth.password_reset', $user, $invitation);
            } else {
                $email = $invitation->email !== null && ! User::query()->withTrashed()->where('email', $invitation->email)->exists() ? $invitation->email : null;
                $user = User::query()->create([
                    'name' => $invitation->name, 'phone_e164' => $phone, 'email' => $email, 'password' => $password, 'status' => UserStatus::Active,
                ]);
                $user->assignRole(Role::Dentist->value);
                $this->audit->record('invitation.accepted', $user, $invitation);
            }
            $invitation->forceFill(['accepted_at' => now(), 'token_hash' => null])->save();
            $token = ($this->issue)($user, $device);

            return ['token' => $token, 'user' => $user];
        });

        if ($result === null) {
            RateLimiter::hit($key, 3600);
            // The audit entry counts towards the per-IP code threshold (AuditedActions); this adds the per-phone one.
            $this->audit->record('auth.activation_failed', null, null, []);
            $this->monitor->codeFailed('activation', $phone, null, countIp: false);

            throw new ApiException(422, 'activation_invalid', 'رمز التفعيل غير صحيح أو انتهت صلاحيته. اطلب رمزًا جديدًا من إدارة المنصة.');
        }
        RateLimiter::clear($key);

        return $result;
    }
}
