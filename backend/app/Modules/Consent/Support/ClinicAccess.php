<?php

declare(strict_types=1);

namespace App\Modules\Consent\Support;

use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use Illuminate\Support\Str;

/**
 * Who may do what on a clinic's own routes (docs/dental-consent-api.md §1–3). The clinic comes from the URL; the
 * caller's active membership there decides. No membership (or an inactive account) and a clinic that doesn't exist
 * get the same 404, so a clinic id reveals nothing. A member without the right membership role gets 403.
 */
final class ClinicAccess
{
    /** The caller's active membership in the clinic, or 404. */
    public static function membership(User $user, string $clinicId): ClinicMembership
    {
        if (! Str::isUuid($clinicId) || ! $user->isActive()) {
            throw self::notFound();
        }
        $membership = ClinicMembership::query()->with('clinic')->where('clinic_id', strtolower($clinicId))
            ->where('user_id', $user->id)->where('status', MembershipStatus::Active->value)->first();

        return $membership ?? throw self::notFound();
    }

    /** Owner or admin of the clinic. */
    public static function manager(User $user, string $clinicId): ClinicMembership
    {
        $membership = self::membership($user, $clinicId);
        if (! $membership->role->managesClinic()) {
            throw self::roleRequired();
        }

        return $membership;
    }

    /** One of the given membership roles. */
    public static function oneOf(User $user, string $clinicId, MembershipRole ...$roles): ClinicMembership
    {
        $membership = self::membership($user, $clinicId);
        if (! in_array($membership->role, $roles, true)) {
            throw self::roleRequired();
        }

        return $membership;
    }

    /** A membership of this clinic by its id, or 404. */
    public static function member(Clinic $clinic, string $membershipId): ClinicMembership
    {
        if (! Str::isUuid($membershipId)) {
            throw self::notFound();
        }

        return ClinicMembership::query()->with('user')->where('clinic_id', $clinic->id)->find(strtolower($membershipId)) ?? throw self::notFound();
    }

    public static function roleRequired(): ApiException
    {
        return ApiException::forbidden('clinic_role_required', 'هذه العملية مقصورة على مالك العيادة أو مديرها.');
    }

    public static function notFound(): ApiException
    {
        return new ApiException(404, 'not_found', 'العنصر المطلوب غير موجود.');
    }
}
