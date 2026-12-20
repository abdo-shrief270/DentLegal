<?php

declare(strict_types=1);

namespace Tests\Unit;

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
}
