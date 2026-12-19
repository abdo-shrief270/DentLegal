<?php

declare(strict_types=1);

namespace App\Modules\Consent\Enums;

use App\Support\Api\ApiException;

/**
 * docs/dental-consent-api.md §9.1 (which replaces the diagram of DENTAL_CONSENT_PLAN.md §6.5). The awaiting_* names
 * say what is still missing. Every status change goes through `assertCanBecome`, so a step the contract doesn't list
 * is refused before anything is written.
 */
enum ConsentStatus: string
{
    case Draft = 'draft';
    case AwaitingPatientReview = 'awaiting_patient_review';
    case AwaitingSignature = 'awaiting_signature';
    case AwaitingDoctorFinalization = 'awaiting_doctor_finalization';
    case Declined = 'declined';
    case Signed = 'signed';
    case Withdrawn = 'withdrawn';
    case Superseded = 'superseded';

    /**
     * The statuses this one may move to (§9.1): presented, the patient finished reading, signed and explicitly
     * confirmed, declined while reading or signing, sent back by the doctor (the signature is discarded), and the
     * phase 5 steps: a session cancelled back to draft (§12.1), finalised, withdrawn and superseded.
     *
     * @return list<self>
     */
    public function next(): array
    {
        return match ($this) {
            self::Draft => [self::AwaitingPatientReview],
            // `→ draft` from these two is the staff cancelling the session before the patient confirmed (§12.1).
            self::AwaitingPatientReview => [self::AwaitingSignature, self::Declined, self::Draft],
            self::AwaitingSignature => [self::AwaitingDoctorFinalization, self::Declined, self::Draft],
            self::AwaitingDoctorFinalization => [self::Signed, self::Draft],
            self::Signed => [self::Withdrawn, self::Superseded],
            self::Declined, self::Withdrawn, self::Superseded => [],
        };
    }

    public function canBecome(self $to): bool
    {
        return in_array($to, $this->next(), true);
    }

    /** 409 `invalid_transition` for a step §9.1 doesn't allow. */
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
