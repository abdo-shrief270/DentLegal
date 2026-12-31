<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Library\ContentRules;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentFile;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\OcrJob;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Support\TokenAbility;
use App\Modules\Identity\Models\User;
use Illuminate\Http\UploadedFile;
use Illuminate\Log\Events\MessageLogged;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Event;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Storage;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/**
 * docs/dental-consent-api.md §9.2–§9.6 (CR-1) on consent records: patient placeholders, the staff document check, the
 * kept examination sheet and its events, and the clinic's time zone. Every value is synthetic.
 */
class RevisedBriefTest extends TestCase
{
    use ConsentRecordFixtures;

    private const SHEET_NAME = 'هالة اختبارية الورقة';

    private const SHEET_MOBILE = '0500000611';

    /** @var list<string> */
    private array $logged = [];

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('documents');
        $this->setUpConsentWorld();
        Event::listen(MessageLogged::class, function (MessageLogged $e): void {
            $this->logged[] = $e->message.' '.json_encode($e->context, JSON_UNESCAPED_UNICODE);
        });
    }

    /** A procedure whose description uses every patient placeholder, one per line. */
    private function procedureWithPatientLines(): Procedure
    {
        return $this->procedureWithTemplate([
            [SectionType::Description, SectionCondition::Always, null, "مقدمة\nالاسم: {{patient_name}}\nالهوية: {{patient_national_id}}\nالجوال: {{patient_mobile}}\nالعمر: {{patient_age}} سنة\nالملف: {{medical_record_number}}\nخاتمة"],
            [SectionType::Risks],
        ]);
    }

    public function test_patient_placeholders_are_filled_when_shown_and_a_missing_optional_line_goes(): void
    {
        $procedure = $this->procedureWithPatientLines();
        $id = $this->createConsent(['procedures' => [['procedure_id' => $procedure->id]]])->assertCreated()->json('data.id');

        // The stored revision keeps the placeholders: no patient value is copied into the content.
        $stored = json_encode(DB::table('consent_customizations')->where('consent_id', $id)->value('content'), JSON_UNESCAPED_UNICODE);
        $this->assertStringContainsString('{{patient_name}}', (string) $stored);
        $this->assertStringNotContainsString('مريض تجريبي للإقرار', (string) $stored);

        $document = $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertOk()->json('data');
        $body = $document['blocks'][0]['body_ar'];
        // The national ID in full, the mobile masked; the age line (no age recorded) is removed whole.
        $this->assertSame("نص مقدمة\nالاسم: مريض تجريبي للإقرار\nالهوية: 1000000017\nالجوال: 05• ••• 0101\nالملف: F-7781\nخاتمة", $body);
        $this->assertStringNotContainsString('{{', json_encode($document['blocks'], JSON_UNESCAPED_UNICODE) ?: '');
        $this->assertStringNotContainsString('0500000101', json_encode($document, JSON_UNESCAPED_UNICODE) ?: '');
        $this->assertSame(['full_name' => 'مريض تجريبي للإقرار', 'national_id' => '1000000017', 'medical_file_no' => 'F-7781',
            'mobile_masked' => '05• ••• 0101', 'mobile_owner' => 'patient', 'age' => null, 'sex' => null], $document['header']['patient']);
    }

    public function test_a_recorded_age_and_a_guardians_mobile_are_shown(): void
    {
        $procedure = $this->procedureWithPatientLines();
        $patientId = $this->postJson('/api/v1/dc/patients', [
            'full_name' => 'طفل تجريبي', 'national_id' => '1000000058', 'mobile' => '0500000612', 'mobile_owner' => 'guardian', 'age' => 9,
        ], $this->headers())->assertCreated()->json('data.id');

        $id = $this->createConsent(['patient_id' => $patientId, 'is_minor' => true, 'procedures' => [['procedure_id' => $procedure->id]]])->assertCreated()->json('data.id');
        $document = $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertOk()->json('data');

        $this->assertStringContainsString("العمر: 9 سنة\n", $document['blocks'][0]['body_ar']);
        // No file number: that line is removed whole, the rest stays in place.
        $this->assertStringEndsWith("العمر: 9 سنة\nخاتمة", $document['blocks'][0]['body_ar']);
        $this->assertSame(['guardian', 9, '05• ••• 0612'], [$document['header']['patient']['mobile_owner'], $document['header']['patient']['age'], $document['header']['patient']['mobile_masked']]);
    }

    public function test_a_required_placeholder_the_patient_lacks_is_refused_at_creation(): void
    {
        $procedure = $this->procedureWithPatientLines();
        // An older patient row (demo data) without a mobile or national ID stays readable but can't fill the text.
        $legacy = $this->patient($this->doctor, $this->clinicA);

        $this->createConsent(['patient_id' => $legacy->id, 'procedures' => [['procedure_id' => $procedure->id]]])
            ->assertStatus(422)->assertJsonPath('error.code', 'placeholder_missing')
            ->assertJsonPath('error.details.placeholder', 'patient_national_id');
        $this->assertSame(0, ConsentRecord::query()->where('patient_id', $legacy->id)->count());
        // Content without patient placeholders still works for that patient.
        $this->createConsent(['patient_id' => $legacy->id])->assertCreated();
    }

    public function test_the_template_rules_accept_the_patient_placeholders(): void
    {
        foreach (ContentRules::PATIENT_PLACEHOLDERS as $name) {
            $this->assertSame([], ContentRules::body("Patient {{{$name}}}", 'en')['errors'], $name);
        }
        $this->assertSame('unknown_placeholder', ContentRules::body('Patient {{patient_birth_date}}', 'en')['errors'][0]['code']);
    }

    public function test_an_identity_document_check_is_recorded_on_the_record_and_in_its_chain(): void
    {
        $this->templateWith(TemplateKind::Ga, [[SectionType::Risks, SectionCondition::Always, null, 'ga risk']]);
        $data = $this->createConsent(['id_document_checked' => true, 'ga_planned' => true])->assertCreated()->json('data');

        foreach ([$data['id'], $data['ga_consent_id']] as $id) {
            $record = ConsentRecord::query()->findOrFail($id);
            $this->assertSame($this->doctor->id, $record->identity_document_checked_by);
            $this->assertNotNull($record->identity_document_checked_at);
            $this->assertSame(['created', 'identity_document_checked'], ConsentEvent::query()->where('consent_id', $id)->orderBy('id')->pluck('event')->all());
        }

        $plain = $this->createConsent()->assertCreated()->json('data.id');
        $this->assertNull(ConsentRecord::query()->findOrFail($plain)->identity_document_checked_at);
        $this->createConsent(['id_document_checked' => 'yes'])->assertStatus(422)->assertJsonPath('error.details.codes.id_document_checked', ['boolean']);
    }

    public function test_a_consent_from_a_read_sheet_links_the_kept_sheet_and_records_each_step(): void
    {
        Http::fake(['docgen.test/ocr/fields' => Http::response(['width' => 1200, 'height' => 900, 'fields' => [
            'full_name' => ['value' => self::SHEET_NAME, 'confidence' => 0.9, 'uncertain' => false, 'box' => null],
            'mobile' => ['value' => self::SHEET_MOBILE, 'confidence' => 0.9, 'uncertain' => false, 'box' => null],
        ]])]);
        $jobId = $this->post('/api/v1/dc/ocr/jobs', ['image' => UploadedFile::fake()->createWithContent('sheet.jpg', $this->image(1200, 900, 'jpeg'))], $this->headers())
            ->assertStatus(202)->json('data.id');
        $this->postJson("/api/v1/dc/ocr/jobs/{$jobId}/confirm", ['patient_id' => $this->patientId, 'corrected_fields' => ['national_id', 'mobile']], $this->headers())->assertNoContent();
        $fileId = OcrJob::query()->findOrFail($jobId)->image_file_id;
        $this->assertSame($this->patientId, ConsentFile::query()->findOrFail($fileId)->patient_id);

        $id = $this->createConsent(['identity_source' => 'ocr', 'ocr_job_id' => $jobId])->assertCreated()->json('data.id');

        $this->assertSame($fileId, ConsentRecord::query()->findOrFail($id)->exam_sheet_file_id);
        $events = ConsentEvent::query()->where('consent_id', $id)->orderBy('id')->get()->keyBy('event');
        $this->assertSame(['created', 'exam_sheet_captured', 'patient_data_confirmed', 'exam_sheet_linked'], $events->keys()->all());
        $this->assertSame(['national_id', 'mobile'], $events['patient_data_confirmed']->metadata['corrected_fields']);
        $this->assertSame($fileId, $events['exam_sheet_captured']->metadata['file_id']);
        $this->assertSame(['file_id' => $fileId, 'ocr_job_id' => $jobId], $events['exam_sheet_linked']->metadata);

        // A sheet a consent links to stays, whatever the retention setting says.
        config(['dentlegal.consent.exam_image_retention_days' => 1]);
        $this->travel(3)->days();
        $this->artisan('dc:ocr-cleanup')->assertSuccessful();
        $this->assertNotNull(ConsentFile::query()->find($fileId));

        // Nothing read from the sheet was written anywhere.
        $written = DB::table('consent_events')->get()->toJson(JSON_UNESCAPED_UNICODE).DB::table('audit_logs')->get()->toJson(JSON_UNESCAPED_UNICODE)
            .DB::table('ocr_jobs')->get()->toJson(JSON_UNESCAPED_UNICODE).implode("\n", $this->logged);
        foreach ([self::SHEET_NAME, 'هالة', self::SHEET_MOBILE, '500000611'] as $value) {
            $this->assertStringNotContainsString($value, $written);
        }
    }

    public function test_the_patients_exam_sheets_are_listed_with_signed_links_and_audited(): void
    {
        Http::fake(['docgen.test/ocr/fields' => Http::response(['width' => 1200, 'height' => 900, 'fields' => []])]);
        $jobId = $this->post('/api/v1/dc/ocr/jobs', ['image' => UploadedFile::fake()->createWithContent('sheet.jpg', $this->image(1200, 900, 'jpeg'))], $this->headers())
            ->assertStatus(202)->json('data.id');
        $uri = "/api/v1/dc/patients/{$this->patientId}/exam-sheets";
        // Not confirmed yet: not the patient's.
        $this->getJson($uri, $this->headers())->assertOk()->assertExactJson(['data' => []]);

        $this->postJson("/api/v1/dc/ocr/jobs/{$jobId}/confirm", ['patient_id' => $this->patientId], $this->headers())->assertNoContent();
        $fileId = OcrJob::query()->findOrFail($jobId)->image_file_id;

        $sheets = $this->getJson($uri, $this->headers())->assertOk()->json('data');
        $this->assertSame([$fileId], array_column($sheets, 'id'));
        $this->assertSame(['id', 'created_at', 'url'], array_keys($sheets[0]));
        $audit = DB::table('audit_logs')->where('action', 'dc.exam_sheet.link_issued')->sole();
        $this->assertSame($fileId, $audit->subject_id);
        $this->assertSame($this->patientId, json_decode((string) $audit->metadata, true)['patient_id']);

        $image = $this->get($sheets[0]['url'])->assertOk()->assertHeader('Content-Type', 'image/jpeg');
        $this->assertSame([1200, 900], array_slice((array) getimagesizefromstring((string) $image->getContent()), 0, 2));
        $this->get(str_replace('signature=', 'signature=0', $sheets[0]['url']))->assertForbidden();

        // Staff need patients.manage or consents.view; another doctor sees nothing.
        $staff = User::factory()->clinicStaff()->create();
        $this->member($this->clinicA, $staff, MembershipRole::Staff);
        $grant = $this->grant($this->clinicA, $staff, $this->doctor, [StaffPermission::ConsentsPrepare]);
        $this->app['auth']->forgetGuards();
        Sanctum::actingAs($staff, [TokenAbility::CLINIC_STAFF]);
        $this->getJson($uri, $this->headers(forDoctor: $this->doctor))->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $grant->update(['permissions' => [StaffPermission::ConsentsView]]);
        $this->getJson($uri, $this->headers(forDoctor: $this->doctor))->assertOk()->assertJsonCount(1, 'data');

        $other = User::factory()->dentist()->create();
        $this->member($this->clinicA, $other, MembershipRole::Doctor);
        $this->actAs($other);
        $this->getJson($uri, $this->headers())->assertNotFound();
    }

    public function test_a_clinic_has_a_time_zone_the_owner_can_change(): void
    {
        $uri = "/api/v1/dc/clinics/{$this->clinicA->id}";
        $this->getJson($uri)->assertOk()->assertJsonPath('data.timezone', 'Asia/Riyadh');

        $this->patchJson($uri, ['timezone' => 'Asia/Dubai'])->assertOk()->assertJsonPath('data.timezone', 'Asia/Dubai');
        $this->patchJson($uri, ['timezone' => 'Mars/Olympus'])->assertStatus(422)->assertJsonPath('error.details.codes.timezone', ['timezone']);
        $this->patchJson($uri, ['timezone' => '+03:00'])->assertStatus(422);
        $this->assertSame('Asia/Dubai', $this->clinicA->refresh()->timezone);

        $created = $this->postJson('/api/v1/dc/clinics', ['name_ar' => 'عيادة تجريبية ثانية'])->assertCreated();
        $created->assertJsonPath('data.timezone', 'Asia/Riyadh');
    }
}
