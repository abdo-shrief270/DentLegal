<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

use App\Support\Api\ApiException;

/**
 * DENTAL_CONSENT_PLAN.md §6.5. The awaiting_* names say what is still missing. Every status change goes through
 * `assertCanBecome`, so a step the diagram doesn't draw is refused before anything is written.
 */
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

    /**
     * The statuses this one may move to: the arrows of §6.5, plus awaiting_fingerprint → awaiting_doctor_finalization,
     * which "the patient may draw in either order" implies (signature first, then the fingerprint completes both).
     * Sending back to draft is the doctor's step from awaiting_doctor_finalization only.
     *
     * @return list<self>
     */
    public function next(): array
    {
        return match ($this) {
            self::Draft => [self::AwaitingPatientReview],
            self::AwaitingPatientReview => [self::AwaitingFingerprint, self::Declined],
            self::AwaitingFingerprint => [self::AwaitingSignature, self::AwaitingDoctorFinalization, self::Declined],
            self::AwaitingSignature => [self::AwaitingDoctorFinalization, self::Declined],
            self::AwaitingDoctorFinalization => [self::Signed, self::Draft],
            self::Signed => [self::Withdrawn, self::Superseded],
            self::Declined, self::Withdrawn, self::Superseded => [],
        };
    }

    public function canBecome(self $to): bool
    {
        return in_array($to, $this->next(), true);
    }

    /** 409 `invalid_transition` for a step §6.5 doesn't allow. */
    public function assertCanBecome(self $to): void
    {
        if (! $this->canBecome($to)) {
            throw new ApiException(409, 'invalid_transition', 'لا يمكن نقل الإقرار إلى هذه الحالة من حالته الحالية.', [
                'from' => $this->value, 'to' => $to->value,
            ]);
        }
    }

    /** No arrow leaves it. */
    public function isTerminal(): bool
    {
        return $this->next() === [];
    }

    /** Signed now or at some point: the record is frozen. */
    public function wasSigned(): bool
    {
        return in_array($this, [self::Signed, self::Withdrawn, self::Superseded], true);
    }
}
