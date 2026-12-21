<?php

declare(strict_types=1);

namespace Tests\Unit;

use App\Modules\Cases\Enums\CaseOutcome;
use App\Modules\Cases\Enums\CaseStage;
use App\Modules\Cases\Enums\CaseStageGroup;
use App\Modules\Cases\Enums\CaseType;
use PHPUnit\Framework\TestCase;

class CaseTypeResponseTest extends TestCase
{
    public function test_complaints_and_notices_get_the_statement_and_the_rest_the_general_reply(): void
    {
        $this->assertSame('statement', CaseType::Complaint->responseType());
        $this->assertSame('statement', CaseType::OfficialNotice->responseType());
        $this->assertSame('general', CaseType::ShariaBoard->responseType());
        $this->assertSame('general', CaseType::Preventive->responseType());
    }

    public function test_every_stage_but_the_settlement_has_its_own_format(): void
    {
        $formats = array_map(fn (CaseStage $s): ?string => $s->responseType(), CaseStage::cases());
        $this->assertSame([null], array_values(array_filter($formats, fn ($f) => $f === null || $f === 'settlement')));
        $this->assertCount(count(CaseStage::cases()), array_unique(array_map(fn ($f) => $f ?? '-', $formats)));
        $this->assertTrue(CaseStage::Settlement->guidanceOnly());
        $this->assertSame([], CaseStage::Settlement->documents());
    }

    public function test_the_groups_and_their_outcomes_cover_every_stage_and_outcome(): void
    {
        $groups = array_unique(array_map(fn (CaseStage $s): string => $s->group()->value, CaseStage::cases()));
        $this->assertEqualsCanonicalizing(array_map(fn ($g) => $g->value, CaseStageGroup::cases()), array_values($groups));
        $outcomes = array_merge(...array_map(fn (CaseStageGroup $g): array => $g->outcomes(), CaseStageGroup::cases()));
        $this->assertEqualsCanonicalizing(CaseOutcome::cases(), $outcomes);
        foreach (CaseStage::cases() as $stage) {
            foreach ($stage->usualNext() as $next) {
                $this->assertNotSame($stage, $next);
            }
        }
    }
}
