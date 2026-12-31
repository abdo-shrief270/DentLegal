<?php

declare(strict_types=1);

namespace App\Modules\Identity\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Models\User;
use App\Modules\Security\AccountLockout;
use App\Modules\Security\SecurityMonitor;
use App\Support\Api\ApiException;
use Illuminate\Support\Facades\Hash;
use Illuminate\Support\Facades\RateLimiter;

/**
 * The one check of a phone number or email with its password, for the apps' sign-in (PasswordLogin) and for
 * Dental Consent's server, which asks for the doctors who sign in there (Partner). It counts failures, locks the account and writes the audit log, so
 * a second way in is never a way around the first one's limits. Wrong details, unknown accounts, disabled accounts and
 * accounts of another kind get the same answer.
 */
final class VerifyPassword
{
    /** bcrypt of a random value nobody knows; only used to spend the same time as a real check. */
    private const DUMMY_HASH = '$2y$12$CGOtfA.aP3fW5dwgdOjSQ.dFhvJwWSAsNim.97TvwcQmFBmaqdV46';

    public function __construct(
        private readonly AuditLogger $audit,
        private readonly AccountLockout $lockout,
        private readonly SecurityMonitor $monitor,
    ) {}

    /**
     * @param  list<Role>  $roles  the kinds of account that may come in here
     * @param  bool  $partner  asked by another program's server: the address is that server's, so it says nothing about who tried
     */
    public function __invoke(string $login, #[\SensitiveParameter] string $password, array $roles, bool $partner = false): User
    {
        $identifier = PasswordLogin::identifier($login);
        $key = 'login:'.hash('sha256', $identifier ?? $login);
        // Per-account lock-out with backoff (Security module): checked before the password, so a locked account
        // gives the same answer whether the password is right or not.
        $this->lockout->ensureNotLocked('app:'.($identifier ?? $login));
        if (RateLimiter::tooManyAttempts($key, (int) config('dentlegal.auth.login_per_identifier_per_hour'))) {
            throw ApiException::rateLimited(RateLimiter::availableIn($key));
        }

        $user = $identifier === null ? null : User::query()->role(array_map(fn (Role $r): string => $r->value, $roles))
            ->where(str_contains($identifier, '@') ? 'email' : 'phone_e164', $identifier)->first();
        // Check against a dummy hash when there is no account (or no password yet), so timing does not reveal it.
        $valid = Hash::check($password, $user->password ?? self::DUMMY_HASH) && $user !== null && $user->password !== null;
        if (! $valid || $user->status !== UserStatus::Active) {
            RateLimiter::hit($key, 3600);
            $this->audit->record('auth.login_failed', null, null, ['reason' => $user === null ? 'unknown' : ($valid ? 'disabled' : 'password')]);
            if (! $partner) {
                $this->monitor->loginFailed('app');
            }
            $locked = $this->lockout->failed('app:'.($identifier ?? $login), 'app', $user?->id);
            if ($locked !== null) {
                throw AccountLockout::lockedException($locked);
            }

            throw new ApiException(422, 'invalid_credentials', 'بيانات الدخول غير صحيحة. تأكد من رقم الجوال أو البريد وكلمة المرور.');
        }
        RateLimiter::clear($key);
        $this->lockout->succeeded('app:'.$identifier);

        return $user;
    }
}
