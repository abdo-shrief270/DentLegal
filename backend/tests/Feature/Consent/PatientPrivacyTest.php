<?php

namespace Tests\Feature\Consent;

use App\Modules\Audit\AuditLog;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Identity\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

/**
 * DENTAL_CONSENT_PLAN.md §12.1: no readable patient name or identifier in responses to failures, in the log or in
 * audit metadata. The values below are synthetic, chosen so that a leak of any part of them is easy to spot.
 */
class PatientPrivacyTest extends TestCase
{
    use ConsentFixtures;

    private const NAME = 'Zephyrine Quillfeather';

    private const NAME_AR = 'زمردة الاختبارية';

    private const NATIONAL_ID = '1987654321';

    private const FILE_NO = 'QX-48213';

    private const MOBILE = '0500000517';

    private const AGE = 87;

    private Clinic $clinic;

    private string $logPath;

    private string $previousIgnoreArgs;

    protected function setUp(): void
    {
        parent::setUp();
        $doctor = $this->actingAsDentist(User::factory()->dentist()->create());
        $this->clinic = $this->clinic($doctor);

        // Everything the application logs goes to a file of this test, written by the normal formatter.
        $this->logPath = sys_get_temp_dir().'/dc-privacy-'.bin2hex(random_bytes(6)).'.log';
        config([
            'logging.default' => 'dc_privacy_test',
            'logging.channels.dc_privacy_test' => ['driver' => 'single', 'path' => $this->logPath, 'level' => 'debug'],
        ]);
        // The worst case: stack traces that carry call arguments (production turns them off in php.ini).
        $this->previousIgnoreArgs = (string) ini_get('zend.exception_ignore_args');
        ini_set('zend.exception_ignore_args', '0');
    }

    protected function tearDown(): void
    {
        ini_set('zend.exception_ignore_args', $this->previousIgnoreArgs);
        @unlink($this->logPath);
        parent::tearDown();
    }

    private function log(): string
    {
        return is_file($this->logPath) ? (string) file_get_contents($this->logPath) : '';
    }

    private function assertNothingReadable(string $text, string $where): void
    {
        foreach ([self::NAME, 'Zephyrine', 'Quillfeather', 'zephyrine', self::NAME_AR, 'زمرد', self::NATIONAL_ID, '987654321', self::FILE_NO, 'QX48213', '48213', self::MOBILE, '500000517', '+966500000517'] as $value) {
            $this->assertStringNotContainsString($value, $text, "{$where} contains a patient value");
        }
    }

    /** @param array<string, mixed> $body */
    private function postPatient(string $uri, array $body): TestResponse
    {
        return $this->postJson("/api/v1/dc/patients{$uri}", $body, ['X-Clinic-Id' => $this->clinic->id]);
    }

    public function test_a_server_error_while_creating_leaks_nothing(): void
    {
        // Force a real database failure in the middle of the transaction (after the patient row, at the name tokens).
        DB::statement('ALTER TABLE patient_name_tokens RENAME TO patient_name_tokens_away');

        $response = $this->postPatient('', ['full_name' => self::NAME.' '.self::NAME_AR, 'national_id' => self::NATIONAL_ID, 'medical_file_no' => self::FILE_NO, 'mobile' => self::MOBILE, 'age' => self::AGE]);

        $response->assertStatus(500)->assertExactJson(['error' => ['code' => 'server_error', 'message' => 'حدث خطأ غير متوقع. حاول مرة أخرى.']]);
        $this->assertNothingReadable($response->getContent() ?: '', 'The response');
        $log = $this->log();
        $this->assertStringContainsString('patient_name_tokens', $log, 'The failure was not logged at all');
        $this->assertNothingReadable($log, 'The log');
        $this->assertSame(0, DB::table('patients')->count(), 'The transaction was not rolled back');
    }

    public function test_a_server_error_while_searching_leaks_nothing(): void
    {
        DB::statement('ALTER TABLE patient_name_tokens RENAME TO patient_name_tokens_away');

        $response = $this->getJson('/api/v1/dc/patients/search?q='.urlencode(self::NAME.' '.self::NAME_AR), ['X-Clinic-Id' => $this->clinic->id]);

        $response->assertStatus(500)->assertJsonPath('error.code', 'server_error');
        $this->assertNothingReadable($response->getContent() ?: '', 'The response');
        $this->assertStringContainsString('patient_name_tokens', $this->log());
        $this->assertNothingReadable($this->log(), 'The log');
    }

    public function test_validation_errors_do_not_repeat_the_input(): void
    {
        $bad = ['full_name' => str_repeat(self::NAME.' ', 20), 'national_id' => '3'.substr(self::NATIONAL_ID, 1), 'medical_file_no' => self::FILE_NO.'<>', 'mobile' => '04'.substr(self::MOBILE, 2)];

        foreach (['', '/match'] as $uri) {
            $response = $this->postPatient($uri, $bad)->assertUnprocessable()->assertJsonValidationErrors(['full_name', 'national_id', 'medical_file_no', 'mobile']);
            $this->assertNothingReadable($response->getContent() ?: '', 'The validation response');
            $this->assertStringNotContainsString('3987654321', $response->getContent() ?: '');
            $this->assertStringNotContainsString('0400000517', $response->getContent() ?: '');
        }
        $this->assertNothingReadable($this->log(), 'The log');
    }

    public function test_duplicates_and_audit_metadata_carry_ids_only(): void
    {
        $body = ['full_name' => self::NAME, 'national_id' => self::NATIONAL_ID, 'medical_file_no' => self::FILE_NO, 'mobile' => self::MOBILE, 'age' => self::AGE, 'id_document_checked' => true];
        $created = $this->postPatient('', $body)->assertCreated();

        foreach ([$this->postPatient('', $body), $this->postPatient('', ['full_name' => self::NAME, 'national_id' => '1000000017', 'mobile' => self::MOBILE, 'medical_file_no' => self::FILE_NO])] as $conflict) {
            $conflict->assertStatus(409);
            $this->assertNothingReadable($conflict->getContent() ?: '', 'The 409 response');
        }
        $this->postPatient('/match', $body)->assertOk();
        $this->getJson('/api/v1/dc/patients/search?q='.self::NATIONAL_ID, ['X-Clinic-Id' => $this->clinic->id])->assertOk()->assertJsonCount(1, 'data');
        $byMobile = $this->getJson('/api/v1/dc/patients/search?q='.self::MOBILE.'&age='.self::AGE, ['X-Clinic-Id' => $this->clinic->id])->assertOk()->assertJsonCount(1, 'data');
        // A list shows the name and file number by design, never the mobile beyond its last four digits.
        $this->assertStringNotContainsString('500000517', $byMobile->getContent() ?: '');
        $this->assertSame('0517', $byMobile->json('data.0.mobile_last4'));
        // The age is stored encrypted: the column never holds the number itself.
        $this->assertNotSame((string) self::AGE, DB::table('patients')->value('age'));

        $this->assertNothingReadable(AuditLog::query()->get()->toJson(JSON_UNESCAPED_UNICODE), 'The audit log');
        $this->assertNothingReadable(DB::table('patient_identifiers')->get()->toJson(JSON_UNESCAPED_UNICODE), 'patient_identifiers');
        $this->assertNothingReadable(DB::table('patients')->get()->toJson(JSON_UNESCAPED_UNICODE), 'patients');
        // Matching, searching and refusing duplicates write nothing to the log.
        $this->assertSame('', $this->log());
        $this->assertSame(self::NAME, $created->json('data.full_name'));
    }
}
