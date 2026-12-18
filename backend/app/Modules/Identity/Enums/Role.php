<?php

declare(strict_types=1);

namespace App\Modules\Identity\Enums;

enum Role: string
{
    case Dentist = 'dentist';
    case Lawyer = 'lawyer';
    case Admin = 'admin';
    // Dental Consent: a clinic employee who works on behalf of doctors. Never reaches the DentLegal routes.
    case ClinicStaff = 'clinic_staff';
}
