<?php

declare(strict_types=1);

namespace App\Modules\Identity\Actions;

use App\Modules\Audit\AuditLogger;
use App\Modules\Consent\Support\TokenAbility;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\User;
use App\Support\Phone;
use Illuminate\Support\Facades\DB;

/**
 * POST /auth/login: a dentist signs in with their phone number or email and their password (no SMS or email
 * provider, decided 6 Dec 2026). The check itself, with its limits, is VerifyPassword.
 */
final class PasswordLogin
{
    public function __construct(
        private readonly AuditLogger $audit,
        private readonly IssueDentistToken $issue,
        private readonly VerifyPassword $verify,
    ) {}

    /**
     * @param  array{platform: string, name?: string|null, app_version?: string|null}  $device
     * @return array{token: string, user: User}
     */
    public function __invoke(string $login, string $password, array $device): array
    {
        // Dental Consent clinic employees sign in here too; they get a `clinic_staff` token (below).
        $user = ($this->verify)($login, $password, [Role::Dentist, Role::ClinicStaff]);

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
