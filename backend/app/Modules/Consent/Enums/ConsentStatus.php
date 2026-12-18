<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

/** DENTAL_CONSENT_PLAN.md §6.5. The awaiting_* names say what is still missing. */
enum ConsentStatus: string
{
    case Draft = 'draft';
    case AwaitingPatientReview = 'awaiting_patient_review';
    case AwaitingFingerprint = 'awaiting_fingerprint';
    case AwaitingSignature = 'awaiting_signature';
    case AwaitingDoctorFinalization = 'awaiting_doctor_finalization';
    case Declined = 'declined';
    case Signed = 'signed';
    case Withdrawn = 'withdrawn';
    case Superseded = 'superseded';

    /** Signed now or at some point: the record is frozen. */
    public function wasSigned(): bool
    {
        return in_array($this, [self::Signed, self::Withdrawn, self::Superseded], true);
    }
}
