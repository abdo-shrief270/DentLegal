<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\SectionType;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Enums\TemplateKind;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Identity\Models\User;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Str;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

/** docs/dental-consent-api.md §12.4: the filters of `GET /dc/consents` and `GET /dc/patients/{patient}/consents`. */
class ConsentSearchTest extends TestCase
{
    use ConsentRecordFixtures;

    /** @var array<string, string> name => consent id */
    private array $c = [];

    /** @var array<string, string> name => patient id */
    private array $p = [];

    protected function setUp(): void
    {
        parent::setUp();
        $this->setUpConsentWorld();
        $this->templateWith(TemplateKind::Ga, [[SectionType::Description]]);
        $general = $this->templateWith(TemplateKind::General, [[SectionType::Description]], specialty: $this->specialty('periodontics'));

        $this->p['one'] = $this->patientId; // مريض تجريبي للإقرار, 1000000017, F-7781, 0500000101, no age
        $this->p['two'] = $this->newPatient('سارة الاختبارية', '2000000025', '0500000102', 30, 'F-100');
        $this->p['three'] = $this->newPatient('Test Sample', '1000000033', '0500000103', 70, null);

        // One: endodontics + oral surgery, signed in March. Two: oral surgery with a GA record. Three: a general record.
        $this->c['one'] = $this->createConsent()->assertCreated()->json('data.id');
        $this->c['two'] = $this->createConsent(['patient_id' => $this->p['two'], 'ga_planned' => true,
            'procedures' => [['procedure_id' => $this->extraction->id, 'placeholders' => ['tooth' => '48']]]])->assertCreated()->json('data.id');
        $this->c['two_ga'] = (string) ConsentRecord::query()->where('parent_id', $this->c['two'])->value('id');
        $this->c['three'] = $this->createConsent(['patient_id' => $this->p['three'], 'kind' => 'general', 'general_template_id' => $general->id, 'procedures' => null])
            ->assertCreated()->json('data.id');

        $this->at('one', '2026-03-01 10:00:00');
        $this->at('two', '2026-03-05 10:00:00');
        $this->at('two_ga', '2026-03-05 10:00:01');
        // 01:30 on 1 June in Riyadh (UTC+3): the clinic's date, not the UTC one, decides.
        $this->at('three', '2026-05-31 22:30:00');
        $this->sign('one', '2026-03-02 09:00:00');
        $this->sign('three', '2026-06-02 09:00:00');
    }

    private function newPatient(string $name, string $nationalId, string $mobile, ?int $age, ?string $fileNo, ?Clinic $clinic = null): string
    {
        return $this->postJson('/api/v1/dc/patients', array_filter(['full_name' => $name, 'national_id' => $nationalId, 'mobile' => $mobile, 'age' => $age, 'medical_file_no' => $fileNo]), $this->headers($clinic))
            ->assertCreated()->json('data.id');
    }

    private function at(string $name, string $utc): void
    {
        DB::table('consent_records')->where('id', $this->c[$name])->update(['created_at' => $utc, 'updated_at' => $utc]);
    }

    private function sign(string $name, string $utc): void
    {
        $consent = ConsentRecord::query()->findOrFail($this->c[$name]);
        $this->signatory($consent);
        DB::table('consent_records')->where('id', $consent->id)->update([...$this->signedColumns($consent), 'signed_at' => $utc]);
        DB::statement('SET CONSTRAINTS ALL IMMEDIATE');
        DB::statement('SET CONSTRAINTS ALL DEFERRED');
    }

    /** @param array<string, mixed> $query */
    private function search(array $query = [], array $headers = []): TestResponse
    {
        return $this->getJson('/api/v1/dc/consents?'.http_build_query($query), $headers + $this->headers());
    }

    /**
     * The names of the consents a search returns, in order.
     *
     * @param  array<string, mixed>  $query
     * @return list<string>
     */
    private function found(array $query): array
    {
        $byId = array_flip($this->c);

        return array_map(fn (string $id): string => $byId[$id] ?? $id, array_column($this->search($query)->assertOk()->json('data'), 'id'));
    }

    private function number(string $name): string
    {
        return (string) ConsentRecord::query()->whereKey($this->c[$name])->value('number');
    }

    public function test_no_filter_lists_everything_newest_first(): void
    {
        $this->assertSame(['three', 'two_ga', 'two', 'one'], $this->found([]));
    }

    public function test_q_finds_a_consent_number_exactly_or_by_prefix(): void
    {
        $two = $this->number('two');
        // A full number is also the prefix of its GA record's number.
        $this->assertSame(['two_ga', 'two'], $this->found(['q' => $two]));
        $this->assertSame(['one'], $this->found(['q' => $this->number('one')]));
        $this->assertSame(['two_ga'], $this->found(['q' => $two.'-GA']));
        $this->assertSame(['two_ga', 'two'], $this->found(['q' => strtolower($two)]));
        $this->assertSame(['two_ga'], $this->found(['q' => $two.'-G']));
        $this->assertSame(['three', 'two_ga', 'two', 'one'], $this->found(['q' => 'DC-'.substr($two, 3, 4)]));
        $this->assertSame(['three', 'two_ga', 'two', 'one'], $this->found(['q' => substr($two, 0, 10)]));
        // Arabic-Indic digits and spaces around it.
        $this->assertSame(['one'], $this->found(['q' => ' '.strtr($this->number('one'), ['0' => '٠', '2' => '٢']).' ']));
        $this->assertSame([], $this->found(['q' => 'DC-2025-000002']));
    }

    public function test_q_finds_the_patient_by_identifier_or_name_words(): void
    {
        $this->assertSame(['two_ga', 'two'], $this->found(['q' => '2000000025']));          // national ID
        $this->assertSame(['two_ga', 'two'], $this->found(['q' => '0500000102']));          // mobile
        $this->assertSame(['two_ga', 'two'], $this->found(['q' => '+966500000102']));
        $this->assertSame(['one'], $this->found(['q' => 'f 7781']));                         // file number, normalised
        $this->assertSame(['two_ga', 'two'], $this->found(['q' => 'ساره']));                // name word, ta marbuta unified
        $this->assertSame(['three'], $this->found(['q' => 'test samp']));                    // words and a prefix
        $this->assertSame(['one'], $this->found(['q' => 'مريض تجريبي']));
        $this->assertSame([], $this->found(['q' => '1999999999']));                          // ten digits never fall into names
        $this->assertSame([], $this->found(['q' => 'غيرموجود']));
    }

    public function test_status_and_kind_take_comma_lists(): void
    {
        $this->assertSame(['three', 'one'], $this->found(['status' => 'signed']));
        $this->assertSame(['two_ga', 'two'], $this->found(['status' => 'draft']));
        $this->assertSame(['three', 'two_ga', 'two', 'one'], $this->found(['status' => 'draft, signed']));
        $this->assertSame(['two', 'one'], $this->found(['kind' => 'treatment']));
        $this->assertSame(['three', 'two_ga'], $this->found(['kind' => 'general,ga']));
        $this->assertSame([], $this->found(['kind' => 'withdrawal']));
    }

    public function test_procedure_and_specialty(): void
    {
        $this->assertSame(['one'], $this->found(['procedure_id' => $this->rct->id]));
        $this->assertSame(['two', 'one'], $this->found(['procedure_id' => $this->extraction->id]));
        // A record with two procedures matches either specialty; a general record matches its template's.
        $this->assertSame(['one'], $this->found(['specialty_id' => $this->rct->specialty_id]));
        // The GA record carries its treatment's specialty.
        $this->assertSame(['two_ga', 'two', 'one'], $this->found(['specialty_id' => $this->extraction->specialty_id]));
        $this->assertSame(['three'], $this->found(['specialty_id' => $this->specialty('periodontics')->id]));
        $this->assertSame([], $this->found(['procedure_id' => (string) Str::uuid()]));
    }

    public function test_dates_are_whole_days_in_the_clinic_time_zone(): void
    {
        $this->assertSame(['two_ga', 'two', 'one'], $this->found(['from' => '2026-03-01', 'to' => '2026-03-05']));
        $this->assertSame(['one'], $this->found(['to' => '2026-03-01']));
        $this->assertSame(['three'], $this->found(['from' => '2026-06-01']));
        $this->assertSame(['two_ga', 'two', 'one'], $this->found(['to' => '2026-05-31']));
        // The same instant is still 31 May in a clinic on UTC.
        $this->clinicA->update(['timezone' => 'UTC']);
        $this->assertSame(['three', 'two_ga', 'two', 'one'], $this->found(['to' => '2026-05-31']));
        $this->assertSame([], $this->found(['from' => '2026-06-01']));
        $this->clinicA->update(['timezone' => 'Asia/Riyadh']);

        $this->assertSame(['three', 'one'], $this->found(['signed_from' => '2026-03-02']));
        $this->assertSame(['one'], $this->found(['signed_from' => '2026-03-02', 'signed_to' => '2026-03-02']));
        $this->assertSame(['three'], $this->found(['signed_from' => '2026-06-02', 'signed_to' => '2026-06-30']));
        $this->assertSame([], $this->found(['signed_to' => '2026-03-01']));
    }

    public function test_has_ga_and_age(): void
    {
        $this->assertSame(['two'], $this->found(['has_ga' => 'true']));
        $this->assertSame(['two'], $this->found(['has_ga' => '1']));
        $this->assertSame(['three', 'two_ga', 'one'], $this->found(['has_ga' => 'false']));
        // Only patients with a recorded age; both ends included.
        $this->assertSame(['two_ga', 'two'], $this->found(['age_min' => 30, 'age_max' => 30]));
        $this->assertSame(['three', 'two_ga', 'two'], $this->found(['age_min' => 0]));
        $this->assertSame(['three'], $this->found(['age_min' => 31]));
        $this->assertSame(['two_ga', 'two'], $this->found(['age_max' => 69]));
        $this->assertSame([], $this->found(['age_min' => 71]));
    }

    public function test_sort_by_signing_time_lists_signed_records_only(): void
    {
        $this->sign('two', '2026-12-01 09:00:00');
        $this->assertSame(['two', 'three', 'one'], $this->found(['sort' => 'signed_at']));
        $this->assertSame(['three', 'two', 'one'], $this->found(['sort' => 'created_at', 'status' => 'signed']));
    }

    public function test_filters_combine_and_page(): void
    {
        $this->assertSame(['two'], $this->found(['q' => 'ساره', 'kind' => 'treatment', 'has_ga' => 'true', 'age_min' => 18, 'from' => '2026-03-01', 'procedure_id' => $this->extraction->id]));
        $this->assertSame([], $this->found(['q' => 'ساره', 'status' => 'signed']));
        $this->assertSame(['one'], $this->found(['status' => 'signed', 'specialty_id' => $this->extraction->specialty_id, 'signed_to' => '2026-04-01']));

        // Pages keep the filters: draft or signed treatment-like records, one per page.
        $seen = [];
        $query = ['kind' => 'treatment,general', 'per_page' => 1];
        do {
            $page = $this->search($query)->assertOk();
            $this->assertCount(1, $page->json('data'));
            $seen[] = $page->json('data.0.id');
            $query['cursor'] = $page->json('meta.next_cursor');
        } while ($query['cursor'] !== null);
        $this->assertSame([$this->c['three'], $this->c['two'], $this->c['one']], $seen);
        $this->assertSame(1, $this->search(['kind' => 'treatment', 'per_page' => 1])->json('meta.per_page'));

        $signed = $this->search(['sort' => 'signed_at', 'per_page' => 1])->assertOk();
        $this->assertSame($this->c['three'], $signed->json('data.0.id'));
        $next = $this->search(['sort' => 'signed_at', 'per_page' => 1, 'cursor' => $signed->json('meta.next_cursor')])->assertOk();
        $this->assertSame($this->c['one'], $next->json('data.0.id'));
        $this->assertNull($next->json('meta.next_cursor'));
    }

    public function test_bad_filter_values_are_422_with_field_codes(): void
    {
        $cases = [
            [['status' => 'signed,nope'], 'status', ['in']],
            [['status' => 'awaiting_fingerprint'], 'status', ['in']],
            [['kind' => 'module'], 'kind', ['in']],
            [['procedure_id' => 'abc'], 'procedure_id', ['uuid']],
            [['specialty_id' => '123'], 'specialty_id', ['uuid']],
            [['patient_id' => 'x'], 'patient_id', ['uuid']],
            [['from' => '01-03-2026'], 'from', ['date_format']],
            [['to' => '2026-02-30'], 'to', ['date_format']],
            [['from' => '2026-03-05', 'to' => '2026-03-01'], 'to', ['after_or_equal']],
            [['signed_from' => 'yesterday'], 'signed_from', ['date_format']],
            [['signed_from' => '2026-03-05', 'signed_to' => '2026-03-01'], 'signed_to', ['after_or_equal']],
            [['has_ga' => 'maybe'], 'has_ga', ['boolean']],
            [['age_min' => 'old'], 'age_min', ['integer']],
            [['age_min' => 121], 'age_min', ['between']],
            [['age_max' => -1], 'age_max', ['between']],
            [['age_min' => 40, 'age_max' => 30], 'age_max', ['gte']],
            [['sort' => 'number'], 'sort', ['in']],
            [['per_page' => 51], 'per_page', ['between']],
            [['per_page' => 0], 'per_page', ['between']],
            [['q' => str_repeat('a', 101)], 'q', ['max']],
            [['q' => ['x']], 'q', ['string']],
        ];
        foreach ($cases as [$query, $field, $codes]) {
            $this->search($query)->assertStatus(422)->assertJsonPath('error.code', 'validation_failed')
                ->assertJsonPath("error.details.codes.{$field}", $codes);
        }
    }

    public function test_a_search_never_leaves_the_callers_doctor_and_clinic(): void
    {
        // Another doctor of the same clinic with a patient of the same national ID, name and file number.
        $other = User::factory()->dentist()->create();
        $this->member($this->clinicA, $other, MembershipRole::Doctor);
        $this->actAs($other);
        $twin = $this->newPatient('مريض تجريبي للإقرار', '1000000017', '0500000101', 30, 'F-7781');
        $theirs = $this->createConsent(['patient_id' => $twin])->assertCreated()->json('data.id');
        $this->assertSame([$theirs], array_column($this->search(['q' => '1000000017'])->json('data'), 'id'));

        // The same doctor in another clinic, with the same patient again.
        $this->actAs($this->doctor);
        $clinicB = $this->clinic($this->doctor);
        $twinB = $this->newPatient('مريض تجريبي للإقرار', '1000000017', '0500000101', 30, 'F-7781', $clinicB);
        $inB = $this->postJson('/api/v1/dc/consents', $this->body(['patient_id' => $twinB]), $this->headers($clinicB))->assertCreated()->json('data.id');

        foreach (['1000000017', '0500000101', 'F-7781', 'مريض تجريبي'] as $q) {
            $this->assertSame(['one'], $this->found(['q' => $q]), $q);
        }
        $this->assertSame(['two_ga', 'two'], $this->found(['age_min' => 30, 'age_max' => 30]));
        $this->assertSame(['three', 'two_ga', 'two', 'one'], $this->found(['q' => 'DC-'.now('Asia/Riyadh')->year]));
        $this->assertSame([], $this->found(['patient_id' => $twin]));
        $this->assertSame([$inB], array_column($this->search(['q' => '1000000017'], $this->headers($clinicB))->json('data'), 'id'));
        $this->assertNotContains($theirs, array_column($this->search(['per_page' => 50])->json('data'), 'id'));
    }

    public function test_who_may_search(): void
    {
        $asStaff = ['X-Doctor-Id' => $this->doctor->id];
        $viewer = User::factory()->clinicStaff()->create();
        $this->member($this->clinicA, $viewer, MembershipRole::Staff);
        $this->grant($this->clinicA, $viewer, $this->doctor, [StaffPermission::ConsentsView]);
        $preparer = User::factory()->clinicStaff()->create();
        $this->member($this->clinicA, $preparer, MembershipRole::Staff);
        $this->grant($this->clinicA, $preparer, $this->doctor, [StaffPermission::ConsentsPrepare, StaffPermission::PatientsManage]);

        $this->actAs($viewer);
        $this->assertCount(2, $this->search(['q' => 'ساره'], $asStaff)->assertOk()->json('data'));
        $this->getJson("/api/v1/dc/patients/{$this->p['two']}/consents", $asStaff + $this->headers())->assertOk()->assertJsonCount(2, 'data');
        $this->actAs($preparer);
        $this->search(['q' => 'ساره'], $asStaff)->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $this->getJson("/api/v1/dc/patients/{$this->p['two']}/consents", $asStaff + $this->headers())->assertForbidden()->assertJsonPath('error.code', 'grant_required');
    }

    public function test_a_patients_consents_newest_first(): void
    {
        $this->createConsent(['patient_id' => $this->p['two']])->assertCreated();
        $response = $this->getJson("/api/v1/dc/patients/{$this->p['two']}/consents", $this->headers())->assertOk();
        $ids = array_column($response->json('data'), 'id');
        $this->assertCount(3, $ids);
        $this->assertSame([$this->c['two_ga'], $this->c['two']], array_slice($ids, 1));
        $this->assertSame(['id', 'number', 'kind', 'status', 'patient', 'procedures_count', 'ga_consent_id', 'parent_id', 'created_at', 'updated_at'],
            array_slice(array_keys($response->json('data.0')), 0, 10));
        $this->assertArrayNotHasKey('meta', $response->json());

        $this->getJson("/api/v1/dc/patients/{$this->p['three']}/consents", $this->headers())->assertOk()->assertJsonPath('data.0.id', $this->c['three']);
        $empty = $this->newPatient('مريض بلا إقرار', '1000000041', '0500000104', null, null);
        $this->getJson("/api/v1/dc/patients/{$empty}/consents", $this->headers())->assertOk()->assertExactJson(['data' => []]);

        // Another doctor's patient, or the patient from another clinic: 404.
        $this->getJson('/api/v1/dc/patients/'.Str::uuid().'/consents', $this->headers())->assertNotFound();
        $this->getJson("/api/v1/dc/patients/{$this->p['two']}/consents", $this->headers($this->clinic($this->doctor)))->assertNotFound();
        $other = User::factory()->dentist()->create();
        $this->member($this->clinicA, $other, MembershipRole::Doctor);
        $this->actAs($other);
        $this->getJson("/api/v1/dc/patients/{$this->p['two']}/consents", $this->headers())->assertNotFound();
    }
}
