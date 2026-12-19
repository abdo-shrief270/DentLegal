<?php

namespace Tests\Unit\Consent;

use App\Modules\Consent\Enums\ConsentStatus as S;
use App\Support\Api\ApiException;
use PHPUnit\Framework\TestCase;

/** docs/dental-consent-api.md §9.1 and §12.1 (cancel-session): only the listed transitions are allowed. */
class ConsentStatusTest extends TestCase
{
    /** The full allowed set; every other pair must be refused. */
    private const ALLOWED = [
        ['draft', 'awaiting_patient_review'],
        ['awaiting_patient_review', 'awaiting_signature'],
        ['awaiting_patient_review', 'declined'],
        ['awaiting_patient_review', 'draft'],
        ['awaiting_signature', 'awaiting_doctor_finalization'],
        ['awaiting_signature', 'declined'],
        ['awaiting_signature', 'draft'],
        ['awaiting_doctor_finalization', 'signed'],
        ['awaiting_doctor_finalization', 'draft'],
        ['signed', 'withdrawn'],
        ['signed', 'superseded'],
    ];

    public function test_every_pair_of_statuses_is_allowed_or_refused_as_drawn(): void
    {
        $allowed = array_map(fn (array $p) => implode('>', $p), self::ALLOWED);
        foreach (S::cases() as $from) {
            foreach (S::cases() as $to) {
                $expected = in_array("{$from->value}>{$to->value}", $allowed, true);
                $this->assertSame($expected, $from->canBecome($to), "{$from->value} → {$to->value}");
            }
        }
    }

    public function test_an_illegal_transition_is_refused_with_409(): void
    {
        try {
            S::Draft->assertCanBecome(S::Signed);
            $this->fail('draft → signed was allowed.');
        } catch (ApiException $e) {
            $this->assertSame(409, $e->status);
            $this->assertSame('invalid_transition', $e->errorCode);
            $this->assertSame(['from' => 'draft', 'to' => 'signed'], $e->details);
        }
        S::Draft->assertCanBecome(S::AwaitingPatientReview);
        $this->addToAssertionCount(1);
    }

    public function test_terminal_statuses_and_signed_ones(): void
    {
        $this->assertSame([S::Declined, S::Withdrawn, S::Superseded], array_values(array_filter(S::cases(), fn (S $s) => $s->isTerminal())));
        $this->assertFalse(S::Signed->canBecome(S::Draft));
        $this->assertFalse(S::Draft->canBecome(S::Draft));
        $this->assertTrue(S::Withdrawn->wasSigned());
    }

    public function test_the_statuses_are_exactly_those_of_the_revised_brief(): void
    {
        $this->assertSame([
            'draft', 'awaiting_patient_review', 'awaiting_signature', 'awaiting_doctor_finalization',
            'declined', 'signed', 'withdrawn', 'superseded',
        ], array_map(fn (S $s) => $s->value, S::cases()));
        // Reading can't skip straight to the doctor, and the patient can't decline once confirmed.
        $this->assertFalse(S::AwaitingPatientReview->canBecome(S::AwaitingDoctorFinalization));
        $this->assertFalse(S::AwaitingDoctorFinalization->canBecome(S::Declined));
    }
}
