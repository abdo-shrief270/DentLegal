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

    /** Only these may act as a doctor in the clinic (create and finalise consents there). */
    public function actsAsDoctor(): bool
    {
        return $this === self::Owner || $this === self::Doctor;
    }

    /** Only these manage the clinic: its details, logo, members and every doctor's grants. */
    public function managesClinic(): bool
    {
        return $this === self::Owner || $this === self::Admin;
    }
}
