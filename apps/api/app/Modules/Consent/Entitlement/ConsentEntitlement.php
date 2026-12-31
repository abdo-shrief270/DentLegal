<?php

declare(strict_types=1);

namespace App\Modules\Consent\Entitlement;

use App\Modules\Identity\Models\User;

/**
 * The one place that decides whether a doctor may use Dental Consent (DENTAL_CONSENT_PLAN.md §3.4). When DentLegal
 * gains subscriptions, another implementation replaces the binding and no consent code changes.
 */
interface ConsentEntitlement
{
    /** May this doctor create and finalise new consents right now? */
    public function allows(User $doctor): EntitlementResult;
}
