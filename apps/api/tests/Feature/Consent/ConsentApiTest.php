<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Entitlement\ConsentEntitlement;
use App\Modules\Consent\Entitlement\EntitlementResult;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\SectionCondition;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Models\ConsentCustomization;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentProcedure;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Models\Patient;
use App\Modules\Consent\Models\Procedure;
use App\Modules\Consent\Models\TreatmentEpisode;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Identity\Models\User;
use Database\Seeders\ConsentDemoTemplateSeeder;
use Illuminate\Database\QueryException;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Storage;
use Illuminate\Support\Str;
use Tests\TestCase;

/** docs/dental-consent-api.md §8: create, list, read and preview consent records. */
class ConsentApiTest extends TestCase
{
    use ConsentRecordFixtures;

    protected function setUp(): void
    {
        parent::setUp();
        $this->setUpConsentWorld();
    }

    public function test_creating_a_treatment_consent_writes_everything_in_one_go(): void
    {
        $response = $this->createConsent()->assertCreated();
        $data = $response->json('data');

        $this->assertMatchesRegularExpression('/^DC-'.now()->format('Y').'-\d{6}$/', $data['number']);
        $this->assertSame('treatment', $data['kind']);
        $this->assertSame('draft', $data['status']);
        $this->assertSame(['id' => $this->patientId, 'full_name' => 'مريض تجريبي للإقرار'], $data['patient']);
        $this->assertSame(2, $data['procedures_count']);
        $this->assertNull($data['ga_consent_id']);
        $this->assertNull($data['parent_id']);
        $this->assertSame(['id' => $this->doctor->id, 'name' => 'د. طبيب تجريبي'], $data['doctor']);
        $this->assertSame($this->clinicA->id, $data['clinic']['id']);
        $this->assertSame(1, $data['current_revision_no']);
        $this->assertFalse($data['uses_draft_content']);
        $this->assertTrue($data['local_anaesthesia']);
        $this->assertFalse($data['ga_planned']);
        $this->assertSame('manual', $data['identity_source']);
        $this->assertNull($data['signed_at']);
        $this->assertSame([$this->rct->id, $this->extraction->id], array_column($data['procedures'], 'procedure_id'));
        $this->assertSame(['tooth' => '36'], $data['procedures'][0]['placeholders']);
        $this->assertSame(1, $data['procedures'][0]['version_no']);
        $this->assertFalse($data['procedures'][0]['is_draft']);
        $this->assertSame(array_keys([
            'id' => 1, 'number' => 1, 'kind' => 1, 'status' => 1, 'patient' => 1, 'procedures_count' => 1, 'ga_consent_id' => 1,
            'parent_id' => 1, 'created_at' => 1, 'updated_at' => 1, 'signed_at' => 1, 'doctor' => 1, 'clinic' => 1, 'procedures' => 1,
            // A general consent's template and field answers (null, {} and [] here)
            'general_template' => 1, 'fields' => 1, 'template_fields' => 1,
            'local_anaesthesia' => 1, 'radiography' => 1, 'ga_planned' => 1, 'is_minor' => 1, 'language_layout' => 1,
            'department' => 1, 'identity_source' => 1, 'current_revision_no' => 1, 'uses_draft_content' => 1,
            // §12.1
            'verification_code' => 1, 'pdf_sha256' => 1, 'finalized_by' => 1, 'withdrawn_at' => 1, 'superseded_at' => 1,
            'supersedes_id' => 1, 'superseded_by_id' => 1, 'children' => 1,
            // §11.1
            'witnesses' => 1,
        ]), array_keys($data));

        $record = ConsentRecord::query()->findOrFail($data['id']);
        $this->assertSame($this->doctor->id, $record->identity_confirmed_by);
        $this->assertNotNull($record->identity_confirmed_at);
        $this->assertSame(1, TreatmentEpisode::query()->count());
        $procedures = ConsentProcedure::query()->where('consent_id', $record->id)->orderBy('ordinal')->get();
        $this->assertSame([1, 2], $procedures->pluck('ordinal')->all());
        $rctTemplate = ConsentTemplate::query()->where('procedure_id', $this->rct->id)->firstOrFail();
        $this->assertSame($rctTemplate->current_version_id, $procedures[0]->template_version_id);

        $revision = ConsentCustomization::query()->where('consent_id', $record->id)->sole();
        $this->assertSame(1, $revision->revision_no);
        $this->assertTrue($revision->is_current);
        $keys = array_column($revision->content, 'key');
        $this->assertSame(['p1.s1', 'p1.s2', 'p2.s1', 'p2.s2', 'm.la.s1', 'm.la.s2', 'p1.s3'], $keys);
        $this->assertSame('نص علاج السن 36', $revision->content[0]['body_ar']);
        $this->assertArrayNotHasKey('header', $revision->content);

        $events = ConsentEvent::query()->where('consent_id', $record->id)->get();
        $this->assertSame(['created'], $events->pluck('event')->all());
        $this->assertSame(['kind' => 'treatment', 'revision_no' => 1, 'procedures_count' => 2], array_intersect_key($events[0]->metadata, array_flip(['kind', 'revision_no', 'procedures_count'])));
        $this->assertSame('dentist', $events[0]->actor_role);
        $this->assertTrue(app(ConsentEvents::class)->verify($record->id)->ok);
    }

    public function test_a_failure_while_composing_writes_nothing(): void
    {
        $unpublished = $this->procedureWithTemplate(publish: false);

        $this->createConsent(['procedures' => [['procedure_id' => $this->rct->id], ['procedure_id' => $unpublished->id]]])
            ->assertStatus(422)->assertJsonPath('error.code', 'template_not_published')
            ->assertJsonPath('error.details.procedure_id', $unpublished->id);

        $this->assertSame(0, ConsentRecord::query()->count());
        $this->assertSame(0, TreatmentEpisode::query()->count());
        $this->assertSame(0, (int) DB::table('consent_number_sequences')->sum('last_value'));
    }

    public function test_creating_a_general_consent(): void
    {
        $general = $this->templateWith(TemplateKind::General, [[SectionType::Description], [SectionType::PatientAck]]);

        $data = $this->createConsent(['kind' => 'general', 'general_template_id' => $general->id, 'procedures' => null, 'local_anaesthesia' => false])
            ->assertCreated()->json('data');

        $this->assertSame('general', $data['kind']);
        $this->assertSame([], $data['procedures']);
        $content = ConsentCustomization::query()->where('consent_id', $data['id'])->sole()->content;
        $this->assertSame(['g.s1', 'g.s2'], array_column($content, 'key'));
        $this->assertSame([$general->id], array_values(array_unique(array_column(array_column($content, 'source'), 'template_id'))));
    }

    public function test_the_general_template_must_be_a_general_one_and_procedures_belong_to_treatment(): void
    {
        $gaTemplate = $this->templateWith(TemplateKind::Ga, [[SectionType::Description]]);

        $this->createConsent(['kind' => 'general', 'general_template_id' => $gaTemplate->id, 'procedures' => null])
            ->assertStatus(422)->assertJsonPath('error.code', 'validation_failed')
            ->assertJsonStructure(['error' => ['details' => ['fields' => ['general_template_id']]]]);
        $this->createConsent(['kind' => 'general', 'general_template_id' => $gaTemplate->id])
            ->assertStatus(422)->assertJsonStructure(['error' => ['details' => ['fields' => ['procedures']]]]);
        $this->createConsent(['general_template_id' => $gaTemplate->id])
            ->assertStatus(422)->assertJsonStructure(['error' => ['details' => ['fields' => ['general_template_id']]]]);
        $this->createConsent(['procedures' => []])->assertStatus(422)->assertJsonStructure(['error' => ['details' => ['fields' => ['procedures']]]]);
        $this->createConsent(['procedures' => array_fill(0, 11, ['procedure_id' => $this->rct->id])])->assertStatus(422);
        $this->createConsent(['procedures' => [['procedure_id' => $this->rct->id, 'placeholders' => ['patient_name' => 'x']]]])->assertStatus(422);
        $this->assertSame(0, ConsentRecord::query()->count());
    }

    public function test_ga_planned_creates_the_linked_ga_record(): void
    {
        $ga = $this->templateWith(TemplateKind::Ga, [[SectionType::Risks, SectionCondition::Always, null, 'ga risk'], [SectionType::Guardian, SectionCondition::Minor]]);

        $data = $this->createConsent(['ga_planned' => true, 'radiography' => true])->assertCreated()->json('data');

        $gaRecord = ConsentRecord::query()->where('parent_id', $data['id'])->sole();
        $this->assertSame($data['number'].'-GA', $gaRecord->number);
        $this->assertSame('ga', $gaRecord->kind->value);
        $this->assertSame(ConsentStatus::Draft, $gaRecord->status);
        $this->assertSame($data['ga_consent_id'], $gaRecord->id);
        $this->assertTrue($data['ga_planned']);
        $this->assertSame(ConsentRecord::query()->findOrFail($data['id'])->episode_id, $gaRecord->episode_id);

        $gaContent = ConsentCustomization::query()->where('consent_id', $gaRecord->id)->where('is_current', true)->sole()->content;
        $this->assertSame([$ga->id], array_values(array_unique(array_column(array_column($gaContent, 'source'), 'template_id'))));
        $this->assertSame(['g.s1'], array_column($gaContent, 'key'));   // no guardian: not a minor; no modules
        $treatmentContent = ConsentCustomization::query()->where('consent_id', $data['id'])->sole()->content;
        $this->assertNotContains($ga->id, array_column(array_column($treatmentContent, 'source'), 'template_id'));
        $this->assertContains('m.rad.s1', array_column($treatmentContent, 'key'));

        $this->assertSame(['created'], ConsentEvent::query()->where('consent_id', $gaRecord->id)->pluck('event')->all());
        $this->getJson("/api/v1/dc/consents/{$gaRecord->id}", $this->headers())->assertOk()
            ->assertJsonPath('data.parent_id', $data['id'])->assertJsonPath('data.kind', 'ga')->assertJsonPath('data.number', $data['number'].'-GA');

        $this->createConsent(['kind' => 'general', 'general_template_id' => $ga->id, 'procedures' => null, 'ga_planned' => true])
            ->assertStatus(422)->assertJsonStructure(['error' => ['details' => ['fields' => ['ga_planned']]]]);
    }

    public function test_a_demo_clinic_composes_from_drafts_with_the_demo_ga_template(): void
    {
        $this->seed(ConsentDemoTemplateSeeder::class);
        $this->clinicA->update(['is_demo' => true]);
        $rct = Procedure::query()->where('code', 'ENDO-RCT')->firstOrFail();

        $data = $this->createConsent(['procedures' => [['procedure_id' => $rct->id, 'placeholders' => ['tooth' => '21']]], 'ga_planned' => true, 'is_minor' => true])
            ->assertCreated()->json('data');

        $this->assertTrue($data['uses_draft_content']);
        $this->assertTrue($data['procedures'][0]['is_draft']);
        $ga = ConsentRecord::query()->findOrFail($data['ga_consent_id']);
        $this->assertTrue($ga->uses_draft_content);
        $preview = $this->postJson("/api/v1/dc/consents/{$ga->id}/preview", [], $this->headers())->assertOk();
        $preview->assertJsonPath('data.watermark', 'draft')->assertJsonPath('data.header.title_en', 'General anaesthesia consent (demo template)');
        $this->assertContains('guardian', array_column($preview->json('data.blocks'), 'section_type'));
        $this->assertSame('21', $preview->json('data.header.procedures.0.placeholders.tooth'));
    }

    public function test_list_filters_and_pages_newest_first(): void
    {
        $this->templateWith(TemplateKind::Ga, [[SectionType::Description]]);
        $first = $this->createConsent()->json('data.id');
        $this->travel(1)->seconds();
        $other = $this->postJson('/api/v1/dc/patients', ['full_name' => 'مريض آخر تجريبي', 'national_id' => '1000000025', 'mobile' => '0500000102'], $this->headers())->json('data.id');
        $second = $this->createConsent(['patient_id' => $other, 'ga_planned' => true])->json('data.id');
        DB::table('consent_records')->where('id', $first)->update(['status' => 'awaiting_patient_review']);
        $gaId = ConsentRecord::query()->where('parent_id', $second)->value('id');

        $ids = fn (string $query): array => array_column($this->getJson("/api/v1/dc/consents{$query}", $this->headers())->assertOk()->json('data'), 'id');

        $all = $ids('');
        $this->assertEqualsCanonicalizing([$second, $gaId], array_slice($all, 0, 2));   // created together
        $this->assertSame($first, $all[2]);
        $this->assertSame([$first], $ids('?status=awaiting_patient_review'));
        $this->assertEqualsCanonicalizing([$second, $gaId], $ids('?status=draft'));
        $this->assertEqualsCanonicalizing([$second, $gaId], $ids("?patient_id={$other}"));
        $this->assertSame([$gaId], $ids('?kind=ga'));
        $this->assertSame([], $ids('?kind=general'));
        $this->getJson('/api/v1/dc/consents?status=bogus', $this->headers())->assertStatus(422);

        $page = $this->getJson('/api/v1/dc/consents?per_page=2', $this->headers())->assertOk();
        $this->assertCount(2, $page->json('data'));
        $cursor = $page->json('meta.next_cursor');
        $this->assertNotNull($cursor);
        $rest = $this->getJson('/api/v1/dc/consents?per_page=2&cursor='.urlencode($cursor), $this->headers())->assertOk();
        $this->assertSame([$first], array_column($rest->json('data'), 'id'));
        $this->assertNull($rest->json('meta.next_cursor'));
        $summary = $rest->json('data.0');
        $this->assertSame(['id', 'number', 'kind', 'status', 'patient', 'procedures_count', 'ga_consent_id', 'parent_id', 'created_at', 'updated_at', 'signed_at'], array_keys($summary));
    }

    public function test_get_returns_the_consent(): void
    {
        $id = $this->createConsent()->json('data.id');

        $this->getJson("/api/v1/dc/consents/{$id}", $this->headers())->assertOk()
            ->assertJsonPath('data.id', $id)->assertJsonPath('data.current_revision_no', 1)
            ->assertJsonPath('data.procedures.1.placeholders.tooth', '48');
        $this->getJson('/api/v1/dc/consents/'.Str::uuid7(), $this->headers())->assertNotFound()->assertJsonPath('error.code', 'not_found');
    }

    public function test_preview_returns_the_document_and_records_the_event_for_that_revision(): void
    {
        Storage::fake('documents');
        $this->post("/api/v1/dc/clinics/{$this->clinicA->id}/branding/logo", ['file' => UploadedFile::fake()->createWithContent('logo.png', $this->image(800, 240)), 'activate' => 1])->assertCreated();
        $this->clinicA->update(['logo_max_height_mm' => 20]);
        $id = $this->createConsent()->json('data.id');

        $doc = $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertOk()->json('data');

        $this->assertSame(['consent_id', 'number', 'revision_no', 'layout', 'watermark', 'header', 'blocks'], array_keys($doc));
        $this->assertSame(1, $doc['revision_no']);
        $this->assertNull($doc['watermark']);
        $this->assertSame('side_by_side', $doc['layout']);
        $header = $doc['header'];
        $this->assertStringContainsString('signature=', $header['clinic']['logo']['url']);
        $this->assertStringContainsString('expires=', $header['clinic']['logo']['url']);
        $this->assertSame(20, $header['clinic']['logo']['height_mm']);
        $this->assertSame(['name' => 'د. طبيب تجريبي', 'licence_no' => 'TEST-LIC-0001'], $header['doctor']);
        $this->assertSame(['full_name' => 'مريض تجريبي للإقرار', 'national_id' => '1000000017', 'medical_file_no' => 'F-7781', 'mobile_masked' => '05• ••• 0101', 'mobile_owner' => 'patient', 'age' => null, 'sex' => null], $header['patient']);
        $this->assertNull($header['department']);
        $this->assertSame('إقرار موافقة مستنيرة', $header['title_ar']);
        $this->assertSame('Informed consent', $header['title_en']);
        $this->assertSame([['name_ar' => 'إجراء تجريبي', 'name_en' => 'Test procedure', 'placeholders' => ['tooth' => '36'], 'fields' => []], ['name_ar' => 'إجراء تجريبي', 'name_en' => 'Test procedure', 'placeholders' => ['tooth' => '48'], 'fields' => []]], $header['procedures']);
        $this->assertSame(now()->toDateString(), $header['date']);
        $this->assertSame(['key', 'group', 'procedure_index', 'section_type', 'condition', 'dedupe_key', 'edit_policy', 'mandatory', 'review_on_change', 'body_ar', 'body_en', 'source'], array_keys($doc['blocks'][0]));
        $this->assertEquals(ConsentCustomization::query()->where('consent_id', $id)->sole()->content, $doc['blocks']);
        $this->assertSame(['template_id', 'version_id', 'section_id'], array_keys($doc['blocks'][0]['source']));

        $events = ConsentEvent::query()->where('consent_id', $id)->orderBy('id')->get();
        $this->assertSame(['created', 'preview_opened'], $events->pluck('event')->all());
        $this->assertSame(['revision_no' => 1], $events[1]->metadata);
        $this->assertSame($events[0]->hash, $events[1]->prev_hash);
        $this->assertTrue(app(ConsentEvents::class)->verify($id)->ok);
    }

    public function test_the_department_and_the_patients_sex_go_into_the_document_header(): void
    {
        $ga = $this->templateWith(TemplateKind::Ga, [[SectionType::Risks, SectionCondition::Always, null, 'ga risk']]);
        Patient::query()->findOrFail($this->patientId)->update(['sex' => 'male']);

        // Trimmed, whitespace collapsed; the GA record of the same episode carries it too.
        $data = $this->createConsent(['department' => "  قسم   التقويم\t", 'ga_planned' => true])->assertCreated()->json('data');
        $this->assertSame('قسم التقويم', $data['department']);
        $this->assertSame('قسم التقويم', ConsentRecord::query()->findOrFail($data['ga_consent_id'])->department);

        $header = $this->postJson("/api/v1/dc/consents/{$data['id']}/preview", [], $this->headers())->assertOk()->json('data.header');
        $this->assertSame('قسم التقويم', $header['department']);
        $this->assertSame('male', $header['patient']['sex']);
        $this->assertSame(['clinic', 'doctor', 'patient', 'department', 'date'], array_slice(array_keys($header), 0, 5));

        // A general consent (no procedures step) takes it as well; blank is no department.
        $general = $this->templateWith(TemplateKind::General, [[SectionType::Description], [SectionType::PatientAck]]);
        $body = ['kind' => 'general', 'general_template_id' => $general->id, 'procedures' => null, 'local_anaesthesia' => false];
        $this->assertSame('Dept. 3', $this->createConsent([...$body, 'department' => 'Dept. 3'])->assertCreated()->json('data.department'));
        $id = $this->createConsent([...$body, 'department' => '   '])->assertCreated()->assertJsonPath('data.department', null)->json('data.id');
        $this->assertNull($this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->json('data.header.department'));

        $this->createConsent(['department' => str_repeat('ق', 61)])->assertUnprocessable()->assertJsonPath('error.details.codes.department', ['max']);
        $this->createConsent(['department' => ['x']])->assertUnprocessable()->assertJsonPath('error.details.codes.department', ['string']);
        $this->assertSame(str_repeat('ق', 60), $this->createConsent(['department' => str_repeat('ق', 60)])->assertCreated()->json('data.department'));
    }

    public function test_preview_without_a_logo_or_licence(): void
    {
        $this->doctor->dentistProfile?->update(['scfhs_license_no' => null]);
        $id = $this->createConsent()->json('data.id');

        $header = $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())->assertOk()->json('data.header');

        $this->assertNull($header['clinic']['logo']);
        $this->assertNull($header['doctor']['licence_no']);
    }

    public function test_preview_is_refused_once_the_record_is_no_longer_a_draft(): void
    {
        $id = $this->createConsent()->json('data.id');
        DB::table('consent_records')->where('id', $id)->update(['status' => 'awaiting_patient_review']);

        $this->postJson("/api/v1/dc/consents/{$id}/preview", [], $this->headers())
            ->assertStatus(409)->assertJsonPath('error.code', 'consent_not_draft');
        $this->assertSame(['created'], ConsentEvent::query()->where('consent_id', $id)->pluck('event')->all());
    }

    public function test_the_same_idempotency_key_returns_the_same_consent(): void
    {
        $first = $this->createConsent([], ['Idempotency-Key' => 'tap-1'])->assertCreated()->json('data');
        $again = $this->createConsent(['local_anaesthesia' => false], ['Idempotency-Key' => 'tap-1'])->assertCreated()->json('data');
        $other = $this->createConsent([], ['Idempotency-Key' => 'tap-2'])->assertCreated()->json('data');

        $this->assertSame($first['id'], $again['id']);
        $this->assertSame($first['number'], $again['number']);
        $this->assertNotSame($first['id'], $other['id']);
        $this->assertSame(2, TreatmentEpisode::query()->count());
        $this->assertSame(1, ConsentEvent::query()->where('consent_id', $first['id'])->count());
    }

    public function test_the_patient_must_be_in_scope(): void
    {
        $colleague = User::factory()->dentist()->create();
        $this->member($this->clinicA, $colleague, MembershipRole::Doctor);
        $theirs = $this->patient($colleague, $this->clinicA);

        $this->createConsent(['patient_id' => $theirs->id])->assertStatus(422)
            ->assertJsonPath('error.details.codes.patient_id', ['not_found']);
        $this->createConsent(['patient_id' => (string) Str::uuid7()])->assertStatus(422);
    }

    public function test_procedures_must_be_active_and_selectable(): void
    {
        $this->extraction->update(['active' => false]);
        $this->createConsent()->assertStatus(422)->assertJsonPath('error.details.codes', ['procedures.1.procedure_id' => ['procedure_not_selectable']]);

        $retired = $this->procedureWithTemplate();
        ConsentTemplate::query()->where('procedure_id', $retired->id)->update(['status' => 'retired']);
        $this->createConsent(['procedures' => [['procedure_id' => $retired->id]]])
            ->assertStatus(422)->assertJsonStructure(['error' => ['details' => ['fields' => ['procedures.0.procedure_id']]]]);
    }

    public function test_the_identity_source_and_the_ocr_job(): void
    {
        $confirmed = $this->ocrJob('confirmed', $this->patientId);
        $completed = $this->ocrJob('completed', $this->patientId);
        $otherPatient = $this->ocrJob('confirmed', $this->patient($this->doctor, $this->clinicA)->id);

        $this->createConsent(['identity_source' => 'ocr'])->assertStatus(422)->assertJsonStructure(['error' => ['details' => ['fields' => ['ocr_job_id']]]]);
        $this->createConsent(['ocr_job_id' => $confirmed])->assertStatus(422)->assertJsonStructure(['error' => ['details' => ['fields' => ['ocr_job_id']]]]);
        $this->createConsent(['identity_source' => 'scan'])->assertStatus(422);
        $this->createConsent(['identity_source' => 'ocr', 'ocr_job_id' => $completed])->assertStatus(422)->assertJsonPath('error.code', 'ocr_job_invalid');
        $this->createConsent(['identity_source' => 'ocr', 'ocr_job_id' => $otherPatient])->assertStatus(422)->assertJsonPath('error.code', 'ocr_job_invalid');

        $colleague = User::factory()->dentist()->create();
        $foreign = $this->ocrJob('confirmed', null, $colleague);
        $this->createConsent(['identity_source' => 'ocr', 'ocr_job_id' => $foreign])->assertStatus(422)->assertJsonPath('error.code', 'ocr_job_invalid');

        $data = $this->createConsent(['identity_source' => 'ocr', 'ocr_job_id' => $confirmed])->assertCreated()->json('data');
        $this->assertSame('ocr', $data['identity_source']);
        // The created event names the job; the reading is recorded after it, with no sheet left to link (none stored).
        $events = ConsentEvent::query()->where('consent_id', $data['id'])->orderBy('id')->get();
        $this->assertSame(['created', 'exam_sheet_captured', 'patient_data_confirmed'], $events->pluck('event')->all());
        $this->assertSame($confirmed, $events[0]->metadata['ocr_job_id']);
        $this->assertSame(['file_id' => null, 'ocr_job_id' => $confirmed], array_intersect_key($events[1]->metadata, ['ocr_job_id' => 1, 'file_id' => 1]));
    }

    public function test_a_doctor_without_entitlement_cannot_create_but_still_lists_and_reads(): void
    {
        $id = $this->createConsent()->json('data.id');
        $this->app->instance(ConsentEntitlement::class, new class implements ConsentEntitlement
        {
            public function allows(User $doctor): EntitlementResult
            {
                return EntitlementResult::deny('subscription_inactive');
            }
        });

        $this->createConsent()->assertForbidden()->assertJsonPath('error.code', 'entitlement_required');
        $this->getJson('/api/v1/dc/consents', $this->headers())->assertOk()->assertJsonCount(1, 'data');
        $this->getJson("/api/v1/dc/consents/{$id}", $this->headers())->assertOk();
        $this->assertSame(1, ConsentRecord::query()->count());
    }

    public function test_the_database_rejects_a_false_signed_through_the_model(): void
    {
        $id = $this->createConsent()->json('data.id');
        $record = fn (): ConsentRecord => ConsentRecord::query()->findOrFail($id);

        $this->assertDatabaseRefuses(fn () => $record()->update(['status' => 'signed']), 'consent_records_signed_check');
        $this->assertDatabaseRefuses(fn () => $record()->update(['signed_at' => now()]), 'consent_records_signed_at_check');
        $this->assertSame(ConsentStatus::Draft, $record()->status);
        $this->expectException(QueryException::class);
        DB::transaction(fn () => ConsentRecord::query()->whereKey($id)->update(['status' => 'signed']));
    }

    public function test_a_demo_flag_on_another_clinic_does_not_leak_drafts(): void
    {
        $demo = $this->clinic($this->doctor);
        $demo->update(['is_demo' => true]);
        $draftOnly = $this->procedureWithTemplate(publish: false);

        $this->createConsent(['procedures' => [['procedure_id' => $draftOnly->id]]])->assertStatus(422)->assertJsonPath('error.code', 'template_not_published');
        $patient = $this->postJson('/api/v1/dc/patients', ['full_name' => 'مريض تجريبي ثالث', 'national_id' => '1000000033', 'mobile' => '0500000103'], $this->headers($demo))->json('data.id');
        $this->postJson('/api/v1/dc/consents', $this->body(['patient_id' => $patient, 'procedures' => [['procedure_id' => $draftOnly->id]]]), $this->headers($demo))
            ->assertCreated()->assertJsonPath('data.uses_draft_content', true);
    }
}
