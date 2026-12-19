<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

/** A user's role inside one clinic. Not the platform role (Identity\Enums\Role). */
enum MembershipRole: string
{
    case Owner = 'owner';
    case Admin = 'admin';
    case Doctor = 'doctor';
    case Staff = 'staff';

    /**
     * Only these may act as a doctor in the clinic (create and finalise consents there). An admin is always a dentist
     * account (added by login like a doctor), so an admin dentist works on their own consents too (DC-D14).
     */
    public function actsAsDoctor(): bool
    {
        return $this !== self::Staff;
    }

    /** Only these manage the clinic: its details, logo, members and every doctor's grants. */
    public function managesClinic(): bool
    {
        return $this === self::Owner || $this === self::Admin;
    }
}
