<?php

declare(strict_types=1);

namespace App\Modules\Consent\Entitlement;

use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\User;

/** Every active DentLegal doctor may use Dental Consent; there is no subscription to check (decision K2). */
final class ActiveDoctorEntitlement implements ConsentEntitlement
{
    public const NOT_A_DOCTOR = 'not_a_doctor';

    public const ACCOUNT_INACTIVE = 'account_inactive';

    public function allows(User $doctor): EntitlementResult
    {
        if (! $doctor->hasRole(Role::Dentist->value)) {
            return EntitlementResult::deny(self::NOT_A_DOCTOR);
        }
        if (! $doctor->isActive()) {
            return EntitlementResult::deny(self::ACCOUNT_INACTIVE);
        }

        return EntitlementResult::allow();
    }
}
