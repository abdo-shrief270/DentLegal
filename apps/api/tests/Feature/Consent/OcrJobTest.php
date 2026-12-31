<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\OcrJobStatus;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Jobs\ReadExamSheet;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\OcrJob;
use App\Modules\Consent\Ocr\ExamSheetImages;
use App\Modules\Consent\Support\TokenAbility;
use App\Modules\Documents\DocumentVault;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\User;
use Illuminate\Database\QueryException;
use Illuminate\Http\Client\Request as HttpRequest;
use Illuminate\Http\UploadedFile;
use Illuminate\Log\Events\MessageLogged;
use Illuminate\Support\Facades\Cache;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Queue;
use Illuminate\Support\Facades\Storage;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** docs/dental-consent-api.md §7: OCR jobs, the cache-only values, confirmation, image retention and isolation. */
class OcrJobTest extends TestCase
{
    use ConsentFixtures;

    /** Synthetic values docgen "reads"; none of them may reach the database or a log. */
    private const NAME = 'سلمى اختبارية التجريبية';

    private const NATIONAL_ID = '1098765431';

    private const FILE_NO = 'SYN-F-77123';

    private const MOBILE = '0500000106';

    private const AGE = 34;

    private User $doctor;

    private Clinic $clinic;

    /** @var list<string> */
    private array $logged = [];

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('documents');
        $this->doctor = User::factory()->dentist()->create();
        $this->clinic = $this->clinic($this->doctor);
        $this->actAs($this->doctor);
        Event::listen(MessageLogged::class, function (MessageLogged $e): void {
            $this->logged[] = $e->message.' '.json_encode($e->context, JSON_UNESCAPED_UNICODE);
        });
    }

    private function fakeDocgen(): void
    {
        Http::fake(['docgen.test/ocr/fields' => Http::response([
            'width' => 1200, 'height' => 900,
            'fields' => [
                'full_name' => ['value' => self::NAME, 'confidence' => 0.91, 'uncertain' => false, 'box' => ['x' => 0.12, 'y' => 0.2, 'w' => 0.4, 'h' => 0.05]],
                'national_id' => ['value' => self::NATIONAL_ID, 'confidence' => 0.62, 'uncertain' => true, 'box' => ['x' => 0.5, 'y' => 0.3, 'w' => 0.2, 'h' => 0.04]],
                'mobile' => ['value' => self::MOBILE, 'confidence' => 0.8, 'uncertain' => false, 'box' => ['x' => 0.5, 'y' => 0.4, 'w' => 0.2, 'h' => 0.04]],
                'age' => ['value' => self::AGE, 'confidence' => 0.7, 'uncertain' => false, 'box' => null],
                'medical_file_no' => ['value' => self::FILE_NO, 'confidence' => 0.88, 'uncertain' => false, 'box' => null],
            ],
        ])]);
    }

    /** @return array<string, string> */
    private function headers(?Clinic $clinic = null, ?User $doctor = null): array
    {
        return array_filter(['X-Clinic-Id' => ($clinic ?? $this->clinic)->id, 'X-Doctor-Id' => $doctor?->id]);
    }

    private function upload(?string $contents = null, string $name = 'sheet.jpg', array $headers = []): TestResponse
    {
        return $this->post('/api/v1/dc/ocr/jobs', [
            'image' => UploadedFile::fake()->createWithContent($name, $contents ?? $this->image(1200, 900, 'jpeg')),
        ], $headers ?: $this->headers());
    }

    private function confirm(string $jobId, string $patientId, array $corrected = [], array $headers = []): TestResponse
    {
        return $this->postJson("/api/v1/dc/ocr/jobs/{$jobId}/confirm", ['patient_id' => $patientId, 'corrected_fields' => $corrected], $headers ?: $this->headers());
    }

    private function completedJob(): OcrJob
    {
        $this->fakeDocgen();
        $id = $this->upload()->assertStatus(202)->json('data.id');

        return OcrJob::query()->findOrFail($id);
    }

    private function assertNoValuesStored(): void
    {
        $rows = json_encode(DB::table('ocr_jobs')->get()->all(), JSON_UNESCAPED_UNICODE).json_encode(DB::table('audit_logs')->get()->all(), JSON_UNESCAPED_UNICODE);
        $logs = implode("\n", $this->logged);
        foreach ([self::NAME, 'سلمى', self::NATIONAL_ID, self::FILE_NO, self::MOBILE, '+966500000106'] as $value) {
            $this->assertStringNotContainsString($value, $rows);
            $this->assertStringNotContainsString($value, $logs);
        }
        $this->assertNotContains('fields', array_keys((array) DB::table('ocr_jobs')->first()));
    }

    public function test_the_happy_path_reads_the_five_fields_into_the_cache_only(): void
    {
        $this->fakeDocgen();
        $response = $this->upload($this->image(1200, 900, 'jpeg'))->assertStatus(202);

        $response->assertJsonPath('data.status', 'completed')
            ->assertJsonPath('data.image', ['width' => 1200, 'height' => 900])
            ->assertJsonPath('data.error_code', null)
            ->assertJsonPath('data.fields.full_name.value', self::NAME)
            ->assertJsonPath('data.fields.national_id.uncertain', true)
            ->assertJsonPath('data.fields.full_name.box', ['x' => 0.12, 'y' => 0.2, 'w' => 0.4, 'h' => 0.05])
            ->assertJsonPath('data.fields.medical_file_no.value', self::FILE_NO)
            ->assertJsonPath('data.fields.mobile.value', self::MOBILE)
            ->assertJsonPath('data.fields.age.value', self::AGE);
        $this->assertSame(['full_name', 'national_id', 'mobile', 'age', 'medical_file_no'], array_keys($response->json('data.fields')));
        $id = $response->json('data.id');
        $this->getJson("/api/v1/dc/ocr/jobs/{$id}", $this->headers())->assertOk()->assertJsonPath('data.fields.national_id.value', self::NATIONAL_ID);

        $job = OcrJob::query()->findOrFail($id);
        $this->assertSame(OcrJobStatus::Completed, $job->status);
        $this->assertEquals(['full_name' => 0.91, 'national_id' => 0.62, 'mobile' => 0.8, 'age' => 0.7, 'medical_file_no' => 0.88], $job->field_confidences);
        $this->assertSame([$this->doctor->id, $this->clinic->id, $this->doctor->id], [$job->doctor_id, $job->clinic_id, $job->created_by]);

        // The image: re-encoded, encrypted in the vault, a sheet row with no consent.
        $file = ConsentFile::query()->findOrFail($job->image_file_id);
        $this->assertSame([ConsentFileKind::ExamSheet, null, $this->clinic->id, 'image/jpeg'], [$file->kind, $file->consent_id, $file->clinic_id, $file->mime]);
        $this->assertStringNotContainsString("\xFF\xD8\xFF", substr((string) Storage::disk('documents')->get($file->storage_key), 0, 64));

        Http::assertSent(fn (HttpRequest $r): bool => $r->url() === 'http://docgen.test/ocr/fields' && $r->hasHeader('X-Docgen-Token', 'docgen-test-token'));
        $this->assertNoValuesStored();
    }

    public function test_values_are_never_written_to_the_database_or_logs_even_after_confirmation(): void
    {
        $job = $this->completedJob();
        $patient = $this->patient($this->doctor, $this->clinic);
        $this->confirm($job->id, $patient->id, ['national_id'])->assertNoContent();

        $this->assertNoValuesStored();
        $cached = Cache::get('dc:ocr:result:'.$job->id);
        $this->assertNull($cached);
    }

    public function test_the_cached_values_are_encrypted(): void
    {
        $job = $this->completedJob();
        $raw = (string) Cache::get('dc:ocr:result:'.$job->id);

        $this->assertNotSame('', $raw);
        $this->assertStringNotContainsString(self::NATIONAL_ID, $raw);
        $this->assertStringNotContainsString(self::NATIONAL_ID, base64_decode($raw));
    }

    public function test_a_completed_job_reads_expired_once_the_cache_entry_is_gone(): void
    {
        $job = $this->completedJob();
        $this->travel(16)->minutes();

        $this->getJson("/api/v1/dc/ocr/jobs/{$job->id}", $this->headers())->assertOk()
            ->assertJsonPath('data.status', 'expired')->assertJsonPath('data.fields', null);
        $this->assertSame(OcrJobStatus::Expired, $job->refresh()->status);

        // Expired can still be confirmed: the app holds what the user reviewed.
        $this->confirm($job->id, $this->patient($this->doctor, $this->clinic)->id)->assertNoContent();
        $this->assertSame(OcrJobStatus::Confirmed, $job->refresh()->status);
    }

    public function test_an_entry_copied_to_another_jobs_key_is_not_accepted(): void
    {
        $first = $this->completedJob();
        $second = $this->completedJob();
        Cache::put('dc:ocr:result:'.$second->id, Cache::get('dc:ocr:result:'.$first->id), 600);

        $this->getJson("/api/v1/dc/ocr/jobs/{$second->id}", $this->headers())->assertJsonPath('data.status', 'expired');
    }

    public function test_confirm_purges_the_cache_and_keeps_the_image_with_the_patient(): void
    {
        $job = $this->completedJob();
        $file = ConsentFile::query()->findOrFail($job->image_file_id);
        $patient = $this->patient($this->doctor, $this->clinic);

        $this->confirm($job->id, $patient->id, ['full_name', 'national_id', 'mobile', 'age'])->assertNoContent();

        $job->refresh();
        $this->assertSame(OcrJobStatus::Confirmed, $job->status);
        $this->assertSame(['full_name', 'national_id', 'mobile', 'age'], $job->corrected_fields);
        $this->assertSame($patient->id, $job->patient_id);   // what a consent with identity_source = ocr checks
        $this->assertNotNull($job->completed_at);
        // §9.4: kept indefinitely, now with its patient; nothing else on the row changed.
        $this->assertSame($file->id, $job->image_file_id);
        $kept = ConsentFile::query()->findOrFail($file->id);
        $this->assertSame([$patient->id, $file->sha256, $file->storage_key], [$kept->patient_id, $kept->sha256, $kept->storage_key]);
        Storage::disk('documents')->assertExists($file->storage_key);
        $this->assertNull(Cache::get('dc:ocr:result:'.$job->id));

        $this->getJson("/api/v1/dc/ocr/jobs/{$job->id}", $this->headers())->assertJsonPath('data.status', 'confirmed')->assertJsonPath('data.fields', null);
        $audit = DB::table('audit_logs')->where('action', 'dc.ocr.confirmed')->sole();
        // jsonb keeps its own key order.
        $this->assertEquals([
            'clinic_id' => $this->clinic->id, 'doctor_id' => $this->doctor->id, 'patient_id' => $patient->id,
            'corrected_fields' => ['full_name', 'national_id', 'mobile', 'age'], 'image_deleted' => false,
            'image_linked' => true, 'file_id' => $file->id,
        ], json_decode($audit->metadata, true));
        $this->assertSame($job->id, $audit->subject_id);

        // The hourly clean-up never touches it, however long it waits.
        $this->travel(400)->days();
        $this->artisan('dc:ocr-cleanup')->assertSuccessful();
        $this->assertNotNull(ConsentFile::query()->find($file->id));
        $this->assertNoValuesStored();
    }

    public function test_a_retention_of_zero_deletes_the_image_on_confirmation(): void
    {
        config(['dentlegal.consent.exam_image_retention_days' => 0]);
        $job = $this->completedJob();
        $file = ConsentFile::query()->findOrFail($job->image_file_id);

        $this->confirm($job->id, $this->patient($this->doctor, $this->clinic)->id)->assertNoContent();

        $this->assertNull($job->refresh()->image_file_id);
        $this->assertNull(ConsentFile::query()->find($file->id));
        Storage::disk('documents')->assertMissing($file->storage_key);
        $this->assertTrue(json_decode((string) DB::table('audit_logs')->where('action', 'dc.ocr.confirmed')->value('metadata'), true)['image_deleted']);
    }

    public function test_the_database_lets_an_exam_sheet_get_its_patient_once_and_nothing_else(): void
    {
        $job = $this->completedJob();
        $patient = $this->patient($this->doctor, $this->clinic);
        $this->confirm($job->id, $patient->id)->assertNoContent();
        $other = $this->patient($this->doctor, $this->clinic);

        foreach ([
            ['patient_id' => $other->id],
            ['patient_id' => null],
            ['sha256' => str_repeat('0', 64)],
        ] as $change) {
            try {
                DB::transaction(fn () => DB::table('consent_files')->where('id', $job->image_file_id)->update($change));
                $this->fail('The update should have been refused.');
            } catch (QueryException $e) {
                $this->assertStringContainsString('insert-only', $e->getMessage());
            }
        }
    }

    public function test_a_second_confirm_is_refused(): void
    {
        $job = $this->completedJob();
        $patient = $this->patient($this->doctor, $this->clinic);
        $this->confirm($job->id, $patient->id)->assertNoContent();

        $this->confirm($job->id, $patient->id)->assertStatus(409)->assertJsonPath('error.code', 'ocr_job_confirmed');
    }

    public function test_retention_keeps_the_image_after_confirmation_until_the_clean_up(): void
    {
        config(['dentlegal.consent.exam_image_retention_days' => 7]);
        $job = $this->completedJob();
        $fileId = $job->image_file_id;

        $this->confirm($job->id, $this->patient($this->doctor, $this->clinic)->id)->assertNoContent();
        $this->assertSame($fileId, $job->refresh()->image_file_id);
        $this->assertNull(Cache::get('dc:ocr:result:'.$job->id));

        $this->travel(6)->days();
        $this->artisan('dc:ocr-cleanup')->assertSuccessful();
        $this->assertNotNull(ConsentFile::query()->find($fileId));

        $this->travel(2)->days();
        $this->artisan('dc:ocr-cleanup')->assertSuccessful();
        $this->assertNull(ConsentFile::query()->find($fileId));
        $this->assertSame(OcrJobStatus::Confirmed, $job->refresh()->status);
    }

    public function test_confirm_needs_a_patient_in_the_same_scope_and_valid_fields(): void
    {
        $job = $this->completedJob();
        $other = User::factory()->dentist()->create();
        $this->member($this->clinic, $other, MembershipRole::Doctor);

        $this->confirm($job->id, $this->patient($other, $this->clinic)->id)->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->confirm($job->id, $this->patient($this->doctor, $this->clinic($this->doctor))->id)->assertNotFound();
        $this->confirm($job->id, $this->patient($this->doctor, $this->clinic)->id, ['birth_date'])->assertStatus(422);
        $this->postJson("/api/v1/dc/ocr/jobs/{$job->id}/confirm", ['corrected_fields' => []], $this->headers())->assertStatus(422);
        $this->assertSame(OcrJobStatus::Completed, $job->refresh()->status);
    }

    public function test_a_job_still_running_or_failed_cannot_be_confirmed(): void
    {
        Queue::fake();
        $id = $this->upload()->assertStatus(202)->assertJsonPath('data.status', 'pending')->assertJsonPath('data.fields', null)->json('data.id');
        Queue::assertPushedOn('consent', ReadExamSheet::class, fn (ReadExamSheet $j): bool => $j->ocrJobId === $id);

        $this->confirm($id, $this->patient($this->doctor, $this->clinic)->id)->assertStatus(409)->assertJsonPath('error.code', 'ocr_job_not_ready');
    }

    public function test_invalid_images_are_refused_by_content(): void
    {
        $this->fakeDocgen();
        // A PNG named .jpg is fine: the bytes decide.
        $this->upload($this->image(800, 600, 'png'), 'sheet.jpg')->assertStatus(202);
        $this->upload($this->image(800, 600, 'webp'), 'sheet.webp')->assertStatus(202);

        $pdf = "%PDF-1.4\n1 0 obj << /Type /Catalog >> endobj\ntrailer << >>\n%%EOF";
        $this->upload($pdf, 'sheet.jpg')->assertStatus(422)->assertJsonPath('error.code', 'ocr_image_invalid')->assertJsonPath('error.details.reason', 'unsupported_type');
        $this->upload('just some text', 'sheet.png')->assertStatus(422)->assertJsonPath('error.details.reason', 'unsupported_type');
        $this->upload($this->image(300, 300, 'gif'), 'sheet.png')->assertStatus(422)->assertJsonPath('error.details.reason', 'unsupported_type');
        $this->upload("\xFF\xD8\xFF".str_repeat('x', 100), 'sheet.jpg')->assertStatus(422)->assertJsonPath('error.details.reason', 'unreadable');
        $this->upload("\xFF\xD8\xFF".str_repeat('x', 10 * 1024 * 1024), 'sheet.jpg')->assertStatus(422)->assertJsonPath('error.details.reason', 'too_large');
        $this->post('/api/v1/dc/ocr/jobs', [], $this->headers())->assertStatus(422)->assertJsonPath('error.code', 'validation_failed');

        $this->assertSame(2, OcrJob::query()->count());
        $this->assertSame(2, ConsentFile::query()->where('kind', 'exam_sheet')->count());
    }

    public function test_the_image_is_re_encoded_upright_without_metadata_and_scaled_down(): void
    {
        $this->fakeDocgen();
        $job = OcrJob::query()->findOrFail($this->upload($this->exifJpeg(600, 300, orientation: 6))->assertStatus(202)->json('data.id'));
        $this->assertSame([300, 600], [$job->image_width, $job->image_height]);
        $stored = $this->storedImage($job);
        $this->assertStringNotContainsString('Exif', $stored);
        $this->assertStringNotContainsString('SyntheticCam', $stored);

        $big = OcrJob::query()->findOrFail($this->upload($this->image(4000, 3000, 'png'), 'big.png')->assertStatus(202)->json('data.id'));
        $this->assertSame([2400, 1800], [$big->image_width, $big->image_height]);
        $this->assertSame([2400, 1800], array_slice((array) getimagesizefromstring($this->storedImage($big)), 0, 2));
    }

    public function test_a_docgen_500_fails_the_job(): void
    {
        Http::fake(['docgen.test/*' => Http::response(['error' => 'boom'], 500)]);

        $this->upload()->assertStatus(202)->assertJsonPath('data.status', 'failed')->assertJsonPath('data.error_code', 'docgen_unavailable');
        $this->assertSame(0, OcrJob::query()->whereNotNull('field_confidences')->count());
        $this->assertTrue(collect($this->logged)->contains(fn (string $line): bool => str_contains($line, 'dc.ocr.failed')));
    }

    public function test_a_docgen_timeout_fails_the_job(): void
    {
        Http::fake(['docgen.test/*' => Http::failedConnection('Operation timed out after 40001 milliseconds')]);

        $this->upload()->assertStatus(202)->assertJsonPath('data.status', 'failed')->assertJsonPath('data.error_code', 'docgen_unavailable');
    }

    public function test_an_image_docgen_cannot_use_fails_at_once_as_unreadable(): void
    {
        Http::fake(['docgen.test/*' => Http::response(['error' => 'unreadable'], 422)]);

        $this->upload()->assertStatus(202)->assertJsonPath('data.status', 'failed')->assertJsonPath('data.error_code', 'unreadable_image');
        Http::assertSentCount(1);
    }

    public function test_a_queued_attempt_is_retried_with_backoff_before_failing(): void
    {
        Queue::fake();
        $id = $this->upload()->assertStatus(202)->json('data.id');
        Http::fake(['docgen.test/*' => Http::response([], 503)]);

        $read = (new ReadExamSheet($id))->withFakeQueueInteractions();
        app()->call([$read, 'handle']);
        $read->assertReleased(3);
        $this->assertSame(OcrJobStatus::Processing, OcrJob::query()->findOrFail($id)->status);

        $final = (new ReadExamSheet($id))->withFakeQueueInteractions();
        $final->job->attempts = 3;
        app()->call([$final, 'handle']);
        $final->assertNotReleased();
        $this->assertSame('docgen_unavailable', OcrJob::query()->findOrFail($id)->error_code);
    }

    public function test_the_clean_up_expires_unconfirmed_jobs_after_a_day(): void
    {
        $completed = $this->completedJob();
        $failed = $this->storedJob(OcrJobStatus::Failed, ['error_code' => 'unreadable_image']);
        $pending = $this->storedJob(OcrJobStatus::Pending);
        config(['dentlegal.consent.exam_image_retention_days' => 30]);
        $confirmedKept = $this->storedJob(OcrJobStatus::Confirmed, ['completed_at' => now()]);
        $files = [$completed->image_file_id, $failed->image_file_id, $pending->image_file_id];

        $this->travel(23)->hours();
        $this->artisan('dc:ocr-cleanup')->assertSuccessful();
        $this->assertSame(4, ConsentFile::query()->where('kind', 'exam_sheet')->count());

        $this->travel(2)->hours();
        $this->artisan('dc:ocr-cleanup')->assertSuccessful();

        $this->assertSame([OcrJobStatus::Expired, OcrJobStatus::Failed, OcrJobStatus::Expired],
            [$completed->refresh()->status, $failed->refresh()->status, $pending->refresh()->status]);
        $this->assertSame('unreadable_image', $failed->error_code);
        $this->assertSame(0, ConsentFile::query()->whereIn('id', $files)->count());
        $this->assertSame([null, null, null], [$completed->image_file_id, $failed->image_file_id, $pending->image_file_id]);
        $this->assertNull(Cache::get('dc:ocr:result:'.$completed->id));
        // A confirmed job inside its retention period is left alone.
        $this->assertNotNull($confirmedKept->refresh()->image_file_id);
        $this->assertSame(OcrJobStatus::Confirmed, $confirmedKept->status);
        // A job that was picked up late does nothing once expired.
        app()->call([new ReadExamSheet($pending->id), 'handle']);
        $this->assertSame(OcrJobStatus::Expired, $pending->refresh()->status);
    }

    /** A job written straight to the database, with a stored image. */
    private function storedJob(OcrJobStatus $status, array $attributes = []): OcrJob
    {
        $file = app(ExamSheetImages::class)->store($this->clinic->id, $this->doctor->id, $this->image(300, 300, 'jpeg'));

        return OcrJob::query()->create([
            'clinic_id' => $this->clinic->id, 'doctor_id' => $this->doctor->id, 'created_by' => $this->doctor->id,
            'status' => $status, 'image_file_id' => $file->id, 'image_width' => 300, 'image_height' => 300, ...$attributes,
        ]);
    }

    // Scope and grants.

    private function staff(array $permissions, ?Clinic $clinic = null): User
    {
        $staff = User::factory()->clinicStaff()->create();
        $this->member($clinic ?? $this->clinic, $staff, MembershipRole::Staff);
        $this->grant($clinic ?? $this->clinic, $staff, $this->doctor, $permissions);
        $this->app['auth']->forgetGuards();
        Sanctum::actingAs($staff, [TokenAbility::CLINIC_STAFF]);

        return $staff;
    }

    public function test_staff_with_patients_manage_work_for_the_doctor(): void
    {
        $job = $this->completedJob();
        $staff = $this->staff([StaffPermission::PatientsManage]);
        $headers = $this->headers(doctor: $this->doctor);

        $this->getJson("/api/v1/dc/ocr/jobs/{$job->id}", $headers)->assertOk()->assertJsonPath('data.status', 'completed');
        $this->fakeDocgen();
        $id = $this->upload(headers: $headers)->assertStatus(202)->json('data.id');
        $created = OcrJob::query()->findOrFail($id);
        $this->assertSame([$this->doctor->id, $staff->id], [$created->doctor_id, $created->created_by]);
        $this->confirm($id, $this->patient($this->doctor, $this->clinic)->id, [], $headers)->assertNoContent();
    }

    public function test_staff_without_patients_manage_are_refused_before_anything_else(): void
    {
        $job = $this->completedJob();
        $this->staff([StaffPermission::ConsentsView, StaffPermission::ConsentsPrepare]);
        $headers = $this->headers(doctor: $this->doctor);

        $this->getJson("/api/v1/dc/ocr/jobs/{$job->id}", $headers)->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $this->upload('not an image', headers: $headers)->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $this->confirm($job->id, $this->patient($this->doctor, $this->clinic)->id, [], $headers)->assertForbidden();
        $this->assertSame(1, OcrJob::query()->count());
    }

    public function test_another_doctor_or_another_clinic_gets_404(): void
    {
        $job = $this->completedJob();
        $patient = $this->patient($this->doctor, $this->clinic);

        // The same doctor, in another of their clinics.
        $second = $this->clinic($this->doctor);
        $this->getJson("/api/v1/dc/ocr/jobs/{$job->id}", $this->headers($second))->assertNotFound()->assertJsonPath('error.code', 'not_found');

        // Another doctor in the same clinic.
        $other = User::factory()->dentist()->create();
        $this->member($this->clinic, $other, MembershipRole::Doctor);
        $this->actAs($other);
        $this->getJson("/api/v1/dc/ocr/jobs/{$job->id}", $this->headers())->assertNotFound();
        $this->confirm($job->id, $patient->id)->assertNotFound();

        // Staff of the doctor in another clinic.
        $this->staff([StaffPermission::PatientsManage], $second);
        $this->getJson("/api/v1/dc/ocr/jobs/{$job->id}", $this->headers($second, $this->doctor))->assertNotFound();

        $this->assertSame(OcrJobStatus::Completed, $job->refresh()->status);
    }

    public function test_a_platform_admin_and_callers_without_a_clinic_are_refused(): void
    {
        $job = $this->completedJob();
        $this->getJson("/api/v1/dc/ocr/jobs/{$job->id}")->assertForbidden()->assertJsonPath('error.code', 'clinic_membership_required');

        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'ocr-admin@dentlegal.test']);
        $admin->assignRole(Role::SuperAdmin->value);
        $this->app['auth']->forgetGuards();
        Sanctum::actingAs($admin, ['*']);
        $this->getJson("/api/v1/dc/ocr/jobs/{$job->id}", $this->headers())->assertForbidden();
        $this->upload(headers: $this->headers())->assertForbidden();
    }

    private function storedImage(OcrJob $job): string
    {
        $file = ConsentFile::query()->findOrFail($job->image_file_id);

        return app(DocumentVault::class)->read($file->id, $file->storage_key, $file->wrapped_key);
    }

    /** A JPEG with an EXIF block: an orientation tag and a synthetic camera model. */
    private function exifJpeg(int $width, int $height, int $orientation): string
    {
        $jpeg = $this->image($width, $height, 'jpeg');
        $model = "SyntheticCam\0";
        // Little-endian TIFF with two IFD0 entries: Orientation (SHORT) and Model (ASCII, stored after the IFD).
        $ifdOffset = 8;
        $dataOffset = $ifdOffset + 2 + 2 * 12 + 4;
        $tiff = "II\x2A\x00".pack('V', $ifdOffset).pack('v', 2)
            .pack('vvV', 0x0112, 3, 1).pack('v', $orientation)."\0\0"
            .pack('vvVV', 0x0110, 2, strlen($model), $dataOffset)
            .pack('V', 0).$model;
        $app1 = "Exif\0\0".$tiff;

        return "\xFF\xD8\xFF\xE1".pack('n', strlen($app1) + 2).$app1.substr($jpeg, 2);
    }
}
