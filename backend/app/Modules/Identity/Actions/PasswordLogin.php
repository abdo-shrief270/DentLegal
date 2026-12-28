<?php

declare(strict_types=1);

namespace App\Modules\Identity\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Support\TokenAbility;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Models\User;
use App\Modules\Security\AccountLockout;
use App\Modules\Security\SecurityMonitor;
use App\Support\Api\ApiException;
use App\Support\Phone;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;

/**
 * POST /auth/login: a dentist signs in with their phone number or email and their password (no SMS or email
 * provider, decided 6 Dec 2026). Wrong details, unknown accounts and disabled accounts get the same answer, so the
 * response says nothing about which numbers or emails exist.
 */
final class PasswordLogin
{
    /** bcrypt of a random value nobody knows; only used to spend the same time as a real check. */
    private const DUMMY_HASH = '$2y$12$CGOtfA.aP3fW5dwgdOjSQ.dFhvJwWSAsNim.97TvwcQmFBmaqdV46';

    public function __construct(
        private readonly AuditLogger $audit,
        private readonly IssueDentistToken $issue,
        private readonly AccountLockout $lockout,
        private readonly SecurityMonitor $monitor,
    ) {}

    /**
     * @param  array{platform: string, name?: string|null, app_version?: string|null}  $device
     * @return array{token: string, user: User}
     */
    public function __invoke(string $login, string $password, array $device): array
    {
        $identifier = self::identifier($login);
        $key = 'login:'.hash('sha256', $identifier ?? $login);
        // Per-account lock-out with backoff (Security module): checked before the password, so a locked account
        // gives the same answer whether the password is right or not.
        $this->lockout->ensureNotLocked('app:'.($identifier ?? $login));
        if (RateLimiter::tooManyAttempts($key, (int) config('dentlegal.auth.login_per_identifier_per_hour'))) {
            throw ApiException::rateLimited(RateLimiter::availableIn($key));
        }

        // Dental Consent clinic employees sign in here too; they get a `clinic_staff` token (below).
        $user = $identifier === null ? null : User::query()->role([Role::Dentist->value, Role::ClinicStaff->value])
            ->where(str_contains($identifier, '@') ? 'email' : 'phone_e164', $identifier)->first();
        // Check against a dummy hash when there is no account (or no password yet), so timing does not reveal it.
        $valid = Hash::check($password, $user->password ?? self::DUMMY_HASH) && $user !== null && $user->password !== null;
        if (! $valid || $user->status !== UserStatus::Active) {
            RateLimiter::hit($key, 3600);
            $this->audit->record('auth.login_failed', null, null, ['reason' => $user === null ? 'unknown' : ($valid ? 'disabled' : 'password')]);
            $this->monitor->loginFailed('app');
            $locked = $this->lockout->failed('app:'.($identifier ?? $login), 'app', $user?->id);
            if ($locked !== null) {
                throw AccountLockout::lockedException($locked);
            }

            throw new ApiException(422, 'invalid_credentials', 'بيانات الدخول غير صحيحة. تأكد من رقم الجوال أو البريد وكلمة المرور.');
        }
        RateLimiter::clear($key);
        $this->lockout->succeeded('app:'.$identifier);

        return DB::transaction(function () use ($user, $device): array {
            // A doctor keeps the doctor token exactly as before; only an account that is not a doctor gets the other.
            $abilities = $user->hasRole(Role::Dentist->value) ? null : [TokenAbility::CLINIC_STAFF];
            $token = ($this->issue)($user, $device, $abilities);
            $this->audit->record('auth.login', $user, $user, ['platform' => $device['platform']]);

            return ['token' => $token, 'user' => $user];
        });
    }

    /** "+966 55 123 4567", "0551234567" or "551234567" → +966551234567; an email → lower case; anything else → null. */
    public static function identifier(string $login): ?string
    {
        $login = trim($login);
        if (str_contains($login, '@')) {
            return filter_var($login, FILTER_VALIDATE_EMAIL) === false ? null : mb_strtolower($login);
        }

        return Phone::normalizeSaudiMobile($login);
    }
}
