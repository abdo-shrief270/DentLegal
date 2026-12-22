<?php

namespace Tests\Feature\Consent;

use App\Modules\Audit\AuditLog;
use App\Modules\Consent\Entitlement\ConsentEntitlement;
use App\Modules\Consent\Entitlement\EntitlementResult;
use App\Modules\Consent\Enums\IdentifierType;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\Patient;
use App\Modules\Consent\Models\PatientIdentifier;
use App\Modules\Consent\Support\BlindIndex;
use App\Modules\Identity\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

/** docs/dental-consent-api.md §4 and the duplicate rules of DENTAL_CONSENT_PLAN.md §7. All people are synthetic. */
class PatientApiTest extends TestCase
{
    use ConsentFixtures;

    private User $doctor;

    private Clinic $clinic;

    protected function setUp(): void
    {
        parent::setUp();
        $this->doctor = $this->actingAsDentist();
        $this->clinic = $this->clinic($this->doctor);
    }

    private int $seq = 0;

    /**
     * Creating needs a national ID and a mobile (§9.2); unless `$defaults` is off, a test that is about something else
     * gets fresh synthetic ones (19000000NN, 0500000NNN).
     *
     * @param  array<string, mixed>  $body
     */
    private function create(array $body, bool $defaults = true): TestResponse
    {
        if ($defaults) {
            $this->seq++;
            $body += ['national_id' => sprintf('19%08d', $this->seq), 'mobile' => sprintf('0500000%03d', $this->seq)];
        }

        return $this->postJson('/api/v1/dc/patients', $body, ['X-Clinic-Id' => $this->clinic->id]);
    }

    /** @param array<string, mixed> $body */
    private function match(array $body): TestResponse
    {
        return $this->postJson('/api/v1/dc/patients/match', $body, ['X-Clinic-Id' => $this->clinic->id]);
    }

    private function search(string $q, int $perPage = 20): TestResponse
    {
        return $this->getJson('/api/v1/dc/patients/search?'.http_build_query(['q' => $q, 'per_page' => $perPage]), ['X-Clinic-Id' => $this->clinic->id]);
    }

    /** @return list<string> */
    private function ids(TestResponse $response): array
    {
        return array_column($response->assertOk()->json('data'), 'id');
    }

    private function newPatientId(string $name, ?string $nationalId = null, ?string $fileNo = null): string
    {
        return $this->create(array_filter(['full_name' => $name, 'national_id' => $nationalId, 'medical_file_no' => $fileNo]))->assertCreated()->json('data.id');
    }

    public function test_a_doctor_creates_a_patient_with_encrypted_values_and_keyed_hashes(): void
    {
        $response = $this->create([
            'full_name' => '  سارة   خالد التجريبية ', 'national_id' => '1000000017', 'medical_file_no' => 'f-209 31', 'mobile' => '٠٥٠ ٠٠٠ ٠٤٤١',
        ])->assertCreated();

        $response->assertExactJson(['data' => [
            'id' => $response->json('data.id'),
            'full_name' => 'سارة خالد التجريبية',
            // The file number comes back as typed (trimmed); only its keyed hash uses the normalised form.
            'identifiers' => [['type' => 'national_id', 'last4' => '0017'], ['type' => 'medical_file_no', 'value' => 'f-209 31']],
            // The mobile is never listed in full, and not among the identifiers.
            'mobile_last4' => '0441',
            'mobile_owner' => 'patient',
            'age' => null,
            'sex' => null,
            'consents_count' => 0,
            'created_at' => $response->json('data.created_at'),
        ]]);
        $this->assertStringNotContainsString('1000000017', $response->getContent());

        $patient = Patient::query()->findOrFail($response->json('data.id'));
        $this->assertSame([$this->doctor->id, $this->clinic->id, $this->doctor->id], [$patient->doctor_id, $patient->clinic_id, $patient->created_by]);
        // Nothing readable in the rows themselves.
        $rawPatient = (array) DB::table('patients')->where('id', $patient->id)->first();
        $this->assertStringNotContainsString('سارة', json_encode($rawPatient, JSON_UNESCAPED_UNICODE) ?: '');
        $rawIdentifiers = DB::table('patient_identifiers')->where('patient_id', $patient->id)->get()->toJson(JSON_UNESCAPED_UNICODE);
        $this->assertStringNotContainsString('1000000017', $rawIdentifiers);
        $this->assertStringNotContainsString('20931', $rawIdentifiers);
        $this->assertStringNotContainsString('0500000441', $rawIdentifiers);
        $this->assertStringNotContainsString('500000441', $response->getContent());
        $mobile = PatientIdentifier::query()->where('patient_id', $patient->id)->where('type', 'mobile')->firstOrFail();
        $this->assertSame(['+966500000441', '0441'], [$mobile->value, $mobile->last4]);
        $this->assertSame(app(BlindIndex::class)->identifierHash(IdentifierType::Mobile, '+966500000441'), $mobile->value_hash);

        $nationalId = PatientIdentifier::query()->where('patient_id', $patient->id)->where('type', 'national_id')->firstOrFail();
        $this->assertSame('1000000017', $nationalId->value);
        $this->assertSame(app(BlindIndex::class)->identifierHash($nationalId->type, '1000000017'), $nationalId->value_hash);
        $fileNo = PatientIdentifier::query()->where('patient_id', $patient->id)->where('type', 'medical_file_no')->firstOrFail();
        $this->assertSame('f-209 31', $fileNo->value);
        $this->assertSame(app(BlindIndex::class)->identifierHash(IdentifierType::MedicalFileNo, 'F20931'), $fileNo->value_hash);

        $tokens = DB::table('patient_name_tokens')->where('patient_id', $patient->id)->pluck('token_hash')->all();
        sort($tokens);
        $expected = app(BlindIndex::class)->nameTokens('سارة خالد التجريبية');
        sort($expected);
        $this->assertSame($expected, $tokens);

        $audit = AuditLog::query()->where('action', 'dc.patient.created')->sole();
        $this->assertSame($patient->id, $audit->subject_id);
        $this->assertSame(['national_id', 'medical_file_no', 'mobile'], $audit->metadata['identifiers']);
        $this->assertFalse($audit->metadata['id_document_checked']);
    }

    public function test_the_national_id_and_the_mobile_are_required(): void
    {
        $this->create(['full_name' => 'Test Patient'], defaults: false)->assertUnprocessable()
            ->assertJsonPath('error.details.codes', ['national_id' => ['required'], 'mobile' => ['required']]);
        $this->create(['full_name' => 'Test Patient', 'national_id' => '1000000017', 'mobile' => ''], defaults: false)->assertUnprocessable()
            ->assertJsonPath('error.details.codes', ['mobile' => ['required']]);
        $this->assertSame(0, Patient::query()->count());
    }

    public function test_the_mobile_is_a_saudi_mobile_in_any_usual_form(): void
    {
        foreach (['0500000201', '500000201', '966500000201', '+966 50 000 0201', '٠٥٠٠٠٠٠٢٠١', '00966500000201'] as $i => $mobile) {
            $id = $this->create(['full_name' => 'Test Patient', 'national_id' => sprintf('11%08d', $i), 'mobile' => $mobile])->assertCreated()->json('data.id');
            $this->assertSame('+966500000201', PatientIdentifier::query()->where('patient_id', $id)->where('type', 'mobile')->firstOrFail()->value, $mobile);
        }
        // Family members may share a number: never unique.
        $this->assertSame(1, PatientIdentifier::query()->where('type', 'mobile')->distinct()->count('value_hash'));

        foreach (['0400000201', '05000002', '+971500000201', 'phone', '05000002011'] as $mobile) {
            $this->create(['full_name' => 'Test Patient', 'national_id' => '1200000001', 'mobile' => $mobile])->assertUnprocessable()
                ->assertJsonPath('error.details.codes.mobile', ['invalid_format']);
        }
    }

    public function test_the_mobile_owner_and_the_age(): void
    {
        $response = $this->create(['full_name' => 'Minor Patient', 'mobile_owner' => 'guardian', 'age' => '٧'])->assertCreated()
            ->assertJsonPath('data.mobile_owner', 'guardian')->assertJsonPath('data.age', 7);
        $patient = Patient::query()->findOrFail($response->json('data.id'));
        $this->assertSame('7', $patient->age);
        $this->assertNotNull($patient->age_recorded_at);
        $raw = (array) DB::table('patients')->where('id', $patient->id)->first();
        $this->assertNotSame('7', $raw['age']);
        $this->assertSame(app(BlindIndex::class)->ageHash(7), $raw['age_hash']);
        $this->assertTrue(AuditLog::query()->where('subject_id', $patient->id)->sole()->metadata['age_recorded']);

        $this->create(['full_name' => 'Adult Patient', 'age' => 0])->assertCreated()->assertJsonPath('data.age', 0)->assertJsonPath('data.mobile_owner', 'patient');
        $this->create(['full_name' => 'Adult Patient', 'age' => 121])->assertUnprocessable()->assertJsonPath('error.details.codes.age', ['between']);
        $this->create(['full_name' => 'Adult Patient', 'age' => 'thirty'])->assertUnprocessable()->assertJsonPath('error.details.codes.age', ['integer']);
        $this->create(['full_name' => 'Adult Patient', 'age' => '-3'])->assertUnprocessable()->assertJsonPath('error.details.codes.age', ['between']);
        $this->create(['full_name' => 'Adult Patient', 'mobile_owner' => 'neighbour'])->assertUnprocessable()->assertJsonPath('error.details.codes.mobile_owner', ['in']);
    }

    public function test_the_sex_is_optional_encrypted_and_one_of_two_values(): void
    {
        $response = $this->create(['full_name' => 'Female Patient', 'sex' => 'female'])->assertCreated()->assertJsonPath('data.sex', 'female');
        $patient = Patient::query()->findOrFail($response->json('data.id'));
        $this->assertSame('female', $patient->sex);
        // Encrypted like the age: nothing readable in the row, and the audit says only that it was recorded.
        $raw = (array) DB::table('patients')->where('id', $patient->id)->first();
        $this->assertIsString($raw['sex']);
        $this->assertStringNotContainsString('female', $raw['sex']);
        $audit = AuditLog::query()->where('subject_id', $patient->id)->sole();
        $this->assertTrue($audit->metadata['sex_recorded']);
        $this->assertStringNotContainsString('female', json_encode($audit->metadata) ?: '');

        $this->getJson('/api/v1/dc/patients/'.$patient->id, ['X-Clinic-Id' => $this->clinic->id])->assertOk()->assertJsonPath('data.sex', 'female');

        // Never required: absent or null leaves it unrecorded.
        $id = $this->create(['full_name' => 'Unknown Sex', 'sex' => null])->assertCreated()->assertJsonPath('data.sex', null)->json('data.id');
        $this->assertNull(DB::table('patients')->where('id', $id)->value('sex'));
        $this->assertFalse(AuditLog::query()->where('subject_id', $id)->sole()->metadata['sex_recorded']);
        $this->create(['full_name' => 'Male Patient', 'sex' => 'male'])->assertCreated()->assertJsonPath('data.sex', 'male');

        $this->create(['full_name' => 'Other Patient', 'sex' => 'other'])->assertUnprocessable()->assertJsonPath('error.details.codes.sex', ['in']);
    }

    public function test_an_identity_document_check_is_recorded_as_who_and_when(): void
    {
        $id = $this->create(['full_name' => 'Checked Patient', 'id_document_checked' => true])->assertCreated()->json('data.id');

        $audit = AuditLog::query()->where('subject_id', $id)->sole();
        $this->assertTrue($audit->metadata['id_document_checked']);
        $this->assertSame($this->doctor->id, $audit->actor_id);
        $this->create(['full_name' => 'Checked Patient', 'id_document_checked' => 'maybe'])->assertUnprocessable()
            ->assertJsonPath('error.details.codes.id_document_checked', ['boolean']);
    }

    public function test_search_by_mobile_comes_first_and_age_filters_every_tier(): void
    {
        $mother = $this->create(['full_name' => 'Family Mother', 'mobile' => '0500000301', 'age' => 41])->assertCreated()->json('data.id');
        $child = $this->create(['full_name' => 'Family Child', 'mobile' => '0500000301', 'mobile_owner' => 'guardian', 'age' => 7])->assertCreated()->json('data.id');
        $this->create(['full_name' => 'Other Person', 'mobile' => '0500000302'])->assertCreated();

        foreach (['0500000301', '+966500000301', '966 50 000 0301', '٠٥٠٠٠٠٠٣٠١'] as $q) {
            $this->assertEqualsCanonicalizing([$mother, $child], $this->ids($this->search($q)), $q);
        }
        $this->assertSame([], $this->ids($this->search('0500000399')));   // a mobile nobody has never searches names
        $found = $this->getJson('/api/v1/dc/patients/search?'.http_build_query(['q' => '0500000301', 'age' => 7]), ['X-Clinic-Id' => $this->clinic->id]);
        $this->assertSame([$child], $this->ids($found));
        $found = $this->getJson('/api/v1/dc/patients/search?'.http_build_query(['q' => 'family', 'age' => 41]), ['X-Clinic-Id' => $this->clinic->id]);
        $this->assertSame([$mother], $this->ids($found));
        // The list never carries the full mobile.
        $this->assertStringNotContainsString('500000301', (string) $this->search('family')->getContent());
        $this->getJson('/api/v1/dc/patients/search?q=family&age=old', ['X-Clinic-Id' => $this->clinic->id])->assertUnprocessable();
    }

    public function test_match_lists_patients_sharing_the_mobile(): void
    {
        $mother = $this->create(['full_name' => 'Family Mother', 'mobile' => '0500000401'])->assertCreated()->json('data.id');

        $this->match(['mobile' => '+966500000401'])->assertOk()->assertJsonPath('data.mobile_matches.0.id', $mother)
            ->assertJsonPath('data.mobile_matches.0.mobile_last4', '0401');
        $this->match(['mobile' => '0500000402'])->assertOk()->assertJsonCount(0, 'data.mobile_matches');
        $this->match(['mobile' => '0400000401'])->assertUnprocessable()->assertJsonPath('error.details.codes.mobile', ['invalid_format']);
    }

    public function test_the_national_id_is_ten_digits_starting_with_1_or_2_without_a_checksum(): void
    {
        // 1000000000 fails the official checksum: accepted, the checksum only flags OCR reads later.
        foreach (['1000000000', '2999999999', '١٠٢٣ ٤٥٦ ٧٨٩', '2023-456-789'] as $id) {
            $this->create(['full_name' => 'Test Patient', 'national_id' => $id])->assertCreated();
        }
        $this->assertSame(1, PatientIdentifier::query()->where('value_hash', app(BlindIndex::class)->identifierHash(IdentifierType::NationalId, '1023456789'))->count());

        foreach (['3000000001', '100000001', '10000000011', '10000000A1', 'ID1000000001'] as $id) {
            $this->create(['full_name' => 'Test Patient', 'national_id' => $id])->assertUnprocessable()
                ->assertJsonPath('error.code', 'validation_failed')->assertJsonValidationErrors('national_id');
        }
    }

    public function test_a_name_is_required_and_needs_letters(): void
    {
        $this->create(['national_id' => '1000000017'])->assertUnprocessable()->assertJsonValidationErrors('full_name');
        $this->create(['full_name' => ' - . '])->assertUnprocessable()->assertJsonValidationErrors('full_name');
        $this->create(['full_name' => str_repeat('ا', 161)])->assertUnprocessable()->assertJsonValidationErrors('full_name');
        $this->create(['full_name' => 'Test Patient', 'medical_file_no' => 'F<1>'])->assertUnprocessable()->assertJsonValidationErrors('medical_file_no');
        $this->create(['full_name' => 'Test Patient', 'medical_file_no' => ' - - '])->assertUnprocessable()->assertJsonValidationErrors('medical_file_no');
        $this->assertSame(0, Patient::query()->count());
    }

    public function test_validation_errors_carry_stable_codes_next_to_the_messages(): void
    {
        $response = $this->create(['full_name' => ' - . ', 'national_id' => '3000000001', 'medical_file_no' => 'F<1>'])->assertUnprocessable();

        $response->assertJsonPath('error.details.codes', [
            'full_name' => ['invalid'], 'national_id' => ['invalid_format'], 'medical_file_no' => ['invalid_format'],
        ]);
        // The messages stay where clients read them today, in Arabic.
        $this->assertSame($response->json('errors'), $response->json('error.details.fields'));
        $this->assertSame('رقم الهوية يتكون من 10 أرقام ويبدأ بـ 1 أو 2.', $response->json('error.details.fields.national_id.0'));

        $this->create([])->assertUnprocessable()->assertJsonPath('error.details.codes.full_name', ['required']);
        $this->create(['full_name' => str_repeat('ا', 161)])->assertJsonPath('error.details.codes.full_name', ['max']);
    }

    public function test_the_same_national_id_is_refused_for_the_same_doctor_and_clinic(): void
    {
        $first = $this->newPatientId('أحمد سالم التجريبي', '1000000017');

        $this->create(['full_name' => 'اسم آخر تجريبي', 'national_id' => '١٠٠٠٠٠٠٠١٧'])->assertStatus(409)
            ->assertJsonPath('error.code', 'patient_duplicate')->assertJsonPath('error.details.patient_id', $first);
        // Confirming a file-number duplicate never overrides the national ID rule.
        $this->create(['full_name' => 'اسم آخر تجريبي', 'national_id' => '1000000017', 'confirm_file_no_duplicate' => true])->assertStatus(409)
            ->assertJsonPath('error.code', 'patient_duplicate');
        $this->assertSame(1, Patient::query()->count());
        $this->assertSame(1, DB::table('patient_name_tokens')->distinct()->count('patient_id'));
    }

    public function test_the_same_file_number_needs_confirmation(): void
    {
        $first = $this->newPatientId('أحمد سالم التجريبي', null, 'F-20931');

        $this->create(['full_name' => 'خالد التجريبي', 'medical_file_no' => 'f20931'])->assertStatus(409)
            ->assertJsonPath('error.code', 'patient_file_no_exists')->assertJsonPath('error.details.patient_id', $first);
        $this->create(['full_name' => 'خالد التجريبي', 'medical_file_no' => 'f20931', 'confirm_file_no_duplicate' => false])->assertStatus(409);
        $this->assertSame(1, Patient::query()->count());

        $second = $this->create(['full_name' => 'خالد التجريبي', 'medical_file_no' => 'f20931', 'confirm_file_no_duplicate' => true])->assertCreated();
        $second->assertJsonPath('data.identifiers.1', ['type' => 'medical_file_no', 'value' => 'f20931']);
        // Search matches every spelling of the number, and each patient shows the number as it was typed.
        foreach (['F-20931', 'F20931', 'f 20931'] as $q) {
            $found = collect($this->search($q)->assertOk()->json('data'))->mapWithKeys(fn (array $p): array => [$p['id'] => collect($p['identifiers'])->firstWhere('type', 'medical_file_no')['value']]);
            $this->assertEquals([$first => 'F-20931', $second->json('data.id') => 'f20931'], $found->all(), $q);
        }
        $this->assertTrue(AuditLog::query()->where('subject_id', $second->json('data.id'))->sole()->metadata['file_no_duplicate_confirmed']);
    }

    public function test_match_reports_id_file_number_and_similar_names_without_writing(): void
    {
        $byId = $this->newPatientId('محمد عبدالله القحطاني', '1000000017');
        $byFileNo = $this->newPatientId('نورة التجريبية', null, 'F-555');
        $similar = $this->newPatientId('محمد عبدالله سعيد القحطاني');
        $this->newPatientId('خالد سالم');
        $before = [Patient::query()->count(), AuditLog::query()->count(), DB::table('patient_name_tokens')->count()];

        $response = $this->match(['full_name' => 'مُحمد عبد الله القحطانى', 'national_id' => '1000000017', 'medical_file_no' => 'f 555'])->assertOk();

        $response->assertJsonPath('data.national_id_match.id', $byId)
            ->assertJsonPath('data.national_id_match.identifiers.0', ['type' => 'national_id', 'last4' => '0017'])
            ->assertJsonPath('data.file_no_match.id', $byFileNo);
        // The patient already found by ID isn't listed again; a longer form of the same name is a possible match.
        $this->assertSame([$similar], array_column($response->json('data.name_matches'), 'id'));
        $this->assertSame($before, [Patient::query()->count(), AuditLog::query()->count(), DB::table('patient_name_tokens')->count()]);

        $this->match(['full_name' => 'محمد عبدالله القحطاني'])->assertOk()
            ->assertJsonPath('data.national_id_match', null)->assertJsonPath('data.file_no_match', null)
            ->assertJsonCount(2, 'data.name_matches');
        $this->assertEqualsCanonicalizing([$byId, $similar], array_column($this->match(['full_name' => 'محمد عبدالله القحطاني'])->json('data.name_matches'), 'id'));
        // A three-word name needs two of its words; one shared word is not similar enough.
        $this->newPatientId('سعد عبدالله الشهري');
        $this->assertCount(2, $this->match(['full_name' => 'محمد عبدالله القحطاني'])->json('data.name_matches'));
        $this->match(['full_name' => 'ماجد'])->assertOk()->assertJsonCount(0, 'data.name_matches');
        $this->match([])->assertUnprocessable()->assertJsonValidationErrors('full_name');
    }

    public function test_match_lists_at_most_five_similar_names(): void
    {
        foreach (range(1, 7) as $i) {
            $this->newPatientId('فهد التجريبي');
        }

        $this->match(['full_name' => 'فهد التجريبي'])->assertOk()->assertJsonCount(5, 'data.name_matches');
    }

    public function test_arabic_spelling_variants_find_the_same_patient(): void
    {
        $ahmad = $this->newPatientId('أحمد مصطفى');
        $fatima = $this->newPatientId('فاطمة إبراهيم');
        $this->newPatientId('خالد سالم');

        foreach (['احمد', 'أحمد', 'إحمد', 'مصطفي', 'مُصطَفى', 'احمد مصطفي'] as $q) {
            $this->assertSame([$ahmad], $this->ids($this->search($q)), $q);
        }
        foreach (['فاطمه', 'فاطمة ابراهيم', 'ابراهيم'] as $q) {
            $this->assertSame([$fatima], $this->ids($this->search($q)), $q);
        }
    }

    public function test_name_search_matches_word_prefixes_and_needs_every_word(): void
    {
        $jonathan = $this->newPatientId('Jonathan Sample');
        $jonas = $this->newPatientId('Jonas Example');
        $abdullah = $this->newPatientId('عبدالله التجريبي');

        $this->assertEqualsCanonicalizing([$jonathan, $jonas], $this->ids($this->search('jon')));
        $this->assertSame([$jonathan], $this->ids($this->search('JONA sam')));
        $this->assertSame([$jonas], $this->ids($this->search('Example jonas')));
        $this->assertSame([], $this->ids($this->search('jon nobody')));
        $this->assertSame([], $this->ids($this->search('athan'))); // inside a word, not a prefix
        $this->assertSame([], $this->ids($this->search('jo'))); // two letters are never a prefix
        $this->assertSame([$abdullah], $this->ids($this->search('عبد التج')));
    }

    public function test_search_by_national_id_then_file_number_then_name(): void
    {
        $byId = $this->newPatientId('Test One', '2000000001', 'A-1');
        // A file number that looks like someone else's national ID: the ID wins.
        $this->newPatientId('Test Two', null, '2000000001');
        $byFileNo = $this->newPatientId('Test Three', null, 'MRN-77');

        $this->search('2000000001')->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $byId)->assertJsonPath('data.0.identifiers.0', ['type' => 'national_id', 'last4' => '0001']);
        $this->assertSame([$byId], $this->ids($this->search('٢٠٠٠ ٠٠٠ ٠٠١')));
        $this->assertSame([$byFileNo], $this->ids($this->search('mrn 77')));
        $this->assertSame([$byId], $this->ids($this->search('a-1')));
        // A national ID nobody has falls through to file numbers.
        $this->assertSame([], $this->ids($this->search('1999999999')));
        $this->assertCount(3, $this->ids($this->search('test')));
    }

    public function test_ten_digits_that_are_not_a_national_id_search_file_numbers_never_names(): void
    {
        $byFileNo = $this->newPatientId('Test Four', null, '0123456789');
        // A name word that starts with the same digits must not be found by a ten-digit query.
        $this->newPatientId('Test 0123456789x');

        $this->assertSame([$byFileNo], $this->ids($this->search('0123456789')));
        $this->assertSame([$byFileNo], $this->ids($this->search('٠١٢٣ ٤٥٦ ٧٨٩')));
        $this->assertSame([], $this->ids($this->search('0123456780')));
        $this->assertSame([], $this->ids($this->search('3123456789')));
    }

    public function test_search_is_cursor_paginated_newest_first(): void
    {
        $ids = [];
        foreach (range(1, 5) as $i) {
            $this->travel($i)->minutes();
            $ids[] = $this->newPatientId("Paged Patient{$i}");
        }

        $first = $this->search('paged', 2)->assertOk();
        $this->assertSame([$ids[4], $ids[3]], array_column($first->json('data'), 'id'));
        $cursor = $first->json('meta.next_cursor');
        $this->assertIsString($cursor);
        $this->assertSame(['path', 'per_page', 'next_cursor', 'prev_cursor'], array_keys($first->json('meta')));

        $second = $this->getJson('/api/v1/dc/patients/search?'.http_build_query(['q' => 'paged', 'per_page' => 2, 'cursor' => $cursor]), ['X-Clinic-Id' => $this->clinic->id]);
        $this->assertSame([$ids[2], $ids[1]], $this->ids($second));
        $this->search('')->assertUnprocessable()->assertJsonValidationErrors('q');
    }

    public function test_show_returns_the_patient_with_consent_count(): void
    {
        $id = $this->newPatientId('Shown Patient', '1000000017', 'F-1');
        $patient = Patient::query()->findOrFail($id);
        $this->consent($patient);
        $this->consent($patient);

        $this->getJson("/api/v1/dc/patients/{$id}", ['X-Clinic-Id' => $this->clinic->id])->assertOk()
            ->assertJsonPath('data.full_name', 'Shown Patient')->assertJsonPath('data.consents_count', 2)
            ->assertJsonPath('data.identifiers', [['type' => 'national_id', 'last4' => '0017'], ['type' => 'medical_file_no', 'value' => 'F-1']])
            ->assertJsonPath('data.mobile_masked', '05• ••• 0001')->assertJsonPath('data.mobile_last4', '0001');
        $this->getJson('/api/v1/dc/patients/00000000-0000-7000-8000-000000000000', ['X-Clinic-Id' => $this->clinic->id])->assertNotFound()->assertJsonPath('error.code', 'not_found');
        $this->getJson('/api/v1/dc/patients/not-a-uuid', ['X-Clinic-Id' => $this->clinic->id])->assertNotFound();
    }

    public function test_patients_always_need_a_clinic(): void
    {
        $this->getJson('/api/v1/dc/patients/search?q=test')->assertForbidden()->assertJsonPath('error.code', 'clinic_membership_required');
        $this->postJson('/api/v1/dc/patients', ['full_name' => 'Test Patient'])->assertForbidden()->assertJsonPath('error.code', 'clinic_membership_required');
    }

    public function test_creating_needs_the_entitlement_and_reading_does_not(): void
    {
        $id = $this->newPatientId('Kept Patient');
        $this->app->instance(ConsentEntitlement::class, new class implements ConsentEntitlement
        {
            public function allows(User $doctor): EntitlementResult
            {
                return EntitlementResult::deny('subscription_expired');
            }
        });

        $this->create(['full_name' => 'New Patient'])->assertForbidden()->assertJsonPath('error.code', 'entitlement_required');
        $this->assertSame([$id], $this->ids($this->search('kept')));
        $this->getJson("/api/v1/dc/patients/{$id}", ['X-Clinic-Id' => $this->clinic->id])->assertOk();
        $this->match(['full_name' => 'Kept Patient'])->assertOk();
    }
}
