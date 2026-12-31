<?php

namespace Tests\Feature\Consent;

use App\Modules\Audit\AuditLog;
use App\Modules\Consent\Enums\ConsentEventType;
use App\Modules\Consent\Enums\ConsentFileKind;
use App\Modules\Consent\Enums\ConsentStatus;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Consent\Models\ConsentTemplate;
use App\Modules\Consent\Records\ConsentEvents;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use Illuminate\Http\Client\ConnectionException;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Str;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** docs/dental-consent-api.md §12.5: portal oversight. Counts and ids only, every read audited. Synthetic data. */
class AdminOversightTest extends TestCase
{
    use ConsentRecordFixtures;

    private const BASE = '/api/v1/admin/dc';

    private const PATIENT_NAME = 'مريض تجريبي للإقرار';

    private const PATIENT_NID = '1000000017';

    private string $consentId;

    private string $number;

    protected function setUp(): void
    {
        parent::setUp();
        config(['dentlegal.docgen.url' => 'http://docgen.test', 'dentlegal.docgen.token' => 'test-docgen-token']);
        $this->setUpConsentWorld();
        $created = $this->createConsent()->assertCreated();
        $this->consentId = $created->json('data.id');
        $this->number = $created->json('data.number');
    }

    private function signInAdmin(): User
    {
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/']);
        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'dc-oversight-admin@dentlegal.test', 'password' => 'password-123', 'name' => 'مشرف تجريبي']);
        $admin->assignRole('super_admin');
        $admin->forceFill(['two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()])->save();
        $this->app['auth']->forgetGuards();
        $this->actingAs($admin, 'web')->withSession([DashboardAuthController::PASSED => time()]);

        return $admin;
    }

    private function assertNoPatientData(TestResponse $response): void
    {
        $body = $response->getContent() ?: '';
        $this->assertStringNotContainsString(self::PATIENT_NAME, $body);
        $this->assertStringNotContainsString(self::PATIENT_NID, $body);
        $this->assertStringNotContainsString($this->patientId, $body);
        $this->assertStringNotContainsString('patient_id', $body);
    }

    private function proposal(string $status): void
    {
        DB::table('template_change_proposals')->insert([
            'id' => (string) Str::uuid7(), 'template_id' => ConsentTemplate::query()->value('id'), 'proposed_by' => $this->doctor->id,
            'status' => $status, 'created_at' => now(), 'updated_at' => now(),
        ]);
    }

    public function test_overview_counts_statuses_people_proposals_and_storage(): void
    {
        $staff = User::factory()->create(['name' => 'موظف تجريبي']);
        $this->member($this->clinicA, $staff, MembershipRole::Staff);
        $second = $this->clinic($this->doctor);
        $signed = $this->signedConsent($this->patient($this->doctor, $second));
        $old = $this->consent($this->patient($this->doctor, $second), attributes: ['status' => ConsentStatus::Declined, 'declined_at' => now()]);
        $this->proposal('pending');
        $this->proposal('pending');
        $this->proposal('rejected');

        $this->signInAdmin();
        $res = $this->getJson(self::BASE.'/overview')->assertOk();

        $res->assertJsonPath('data.clinics', 2)->assertJsonPath('data.doctors', 1)->assertJsonPath('data.staff', 1)
            ->assertJsonPath('data.consents_by_status.draft', 1)->assertJsonPath('data.consents_by_status.signed', 1)
            ->assertJsonPath('data.consents_by_status.declined', 1)->assertJsonPath('data.consents_by_status.withdrawn', 0)
            ->assertJsonPath('data.signed_last_30_days', 1)->assertJsonPath('data.pending_proposals', 2);
        $this->assertSame(array_map(fn (ConsentStatus $s): string => $s->value, ConsentStatus::cases()), array_keys($res->json('data.consents_by_status')));

        $sizes = DB::table('consent_files')->selectRaw('kind, count(*) as n, sum(size_bytes) as b')->groupBy('kind')->pluck('b', 'kind');
        $this->assertSame((int) DB::table('consent_files')->sum('size_bytes'), $res->json('data.storage.bytes'));
        $this->assertSame(DB::table('consent_files')->count(), $res->json('data.storage.files'));
        $this->assertSame((int) $sizes['final_pdf'], $res->json('data.storage.by_kind.final_pdf.bytes'));
        $this->assertSame(['files' => 0, 'bytes' => 0], $res->json('data.storage.by_kind.logo'));
        $this->assertSame(array_map(fn (ConsentFileKind $k): string => $k->value, ConsentFileKind::cases()), array_keys($res->json('data.storage.by_kind')));
        $this->assertNoPatientData($res);
        $this->assertNotNull($signed->signed_at);
        $this->assertSame('declined', $old->status->value);
    }

    public function test_clinics_list_counts_search_and_cursor_paging(): void
    {
        $other = Clinic::query()->create(['name_ar' => 'عيادة الشمال التجريبية', 'name_en' => 'North Test Clinic', 'created_by' => $this->doctor->id, 'created_at' => now()->subDay()]);
        $staff = User::factory()->create();
        $this->member($this->clinicA, $staff, MembershipRole::Staff);
        $signed = $this->signedConsent($this->patient($this->doctor, $this->clinicA));
        $bytes = (int) DB::table('consent_files')->where('clinic_id', $this->clinicA->id)->sum('size_bytes');

        $this->signInAdmin();
        $all = $this->getJson(self::BASE.'/clinics')->assertOk()->assertJsonCount(2, 'data');
        $this->assertSame([$this->clinicA->id, $other->id], array_column($all->json('data'), 'id'));
        $row = $all->json('data.0');
        $this->assertSame([2, 1, 2, $bytes], [$row['members_count'], $row['doctors_count'], $row['consents_count'], $row['storage_bytes']]);
        $this->assertGreaterThan(0, $bytes);
        $this->assertSame([0, 0, 0, 0], [$all->json('data.1.members_count'), $all->json('data.1.doctors_count'), $all->json('data.1.consents_count'), $all->json('data.1.storage_bytes')]);
        $this->assertNoPatientData($all);

        $this->getJson(self::BASE.'/clinics?q=north')->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $other->id);
        $this->getJson(self::BASE.'/clinics?q='.urlencode('الشمال'))->assertJsonCount(1, 'data');
        $this->getJson(self::BASE.'/clinics?q=%25')->assertJsonCount(0, 'data');

        $first = $this->getJson(self::BASE.'/clinics?per_page=1')->assertJsonCount(1, 'data')->assertJsonPath('data.0.id', $this->clinicA->id);
        $cursor = $first->json('meta.next_cursor');
        $this->assertNotNull($cursor);
        $this->getJson(self::BASE.'/clinics?per_page=1&cursor='.$cursor)->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $other->id)->assertJsonPath('meta.next_cursor', null);
        $this->assertSame('signed', $signed->status->value);
    }

    public function test_audit_lists_events_across_clinics_with_filters_and_no_patient_data(): void
    {
        $this->postJson("/api/v1/dc/consents/{$this->consentId}/preview", [], $this->headers())->assertOk();
        $otherDoctor = User::factory()->dentist()->create(['name' => 'د. طبيب آخر']);
        $otherClinic = $this->clinic($otherDoctor);
        $foreign = $this->consent($this->patient($otherDoctor, $otherClinic));
        app(ConsentEvents::class)->record($foreign, ConsentEventType::Created, $otherDoctor, 'owner', ['kind' => 'treatment']);

        $this->signInAdmin();
        $all = $this->getJson(self::BASE.'/audit')->assertOk();
        $numbers = array_unique(array_column($all->json('data'), 'consent_number'));
        $this->assertEqualsCanonicalizing([$this->number, $foreign->number], $numbers);
        $this->assertNoPatientData($all);
        // Newest first.
        $ids = array_column($all->json('data'), 'id');
        $sorted = $ids;
        rsort($sorted);
        $this->assertSame($sorted, $ids);

        $preview = $this->getJson(self::BASE.'/audit?event=preview_opened')->assertOk()->assertJsonCount(1, 'data');
        $preview->assertJsonPath('data.0.consent_number', $this->number)->assertJsonPath('data.0.clinic_name', 'عيادة تجريبية')
            ->assertJsonPath('data.0.actor.id', $this->doctor->id)->assertJsonPath('data.0.actor.name', 'د. طبيب تجريبي')
            ->assertJsonPath('data.0.metadata.revision_no', 1);

        $this->getJson(self::BASE.'/audit?consent_number='.$foreign->number)->assertJsonCount(1, 'data')->assertJsonPath('data.0.event', 'created');
        $this->getJson(self::BASE.'/audit?event=created,preview_opened&consent_number='.$this->number)->assertJsonCount(2, 'data');
        $this->getJson(self::BASE.'/audit?from='.now()->addDays(2)->toDateString())->assertJsonCount(0, 'data');
        $this->getJson(self::BASE.'/audit?to='.now()->subDays(2)->toDateString())->assertJsonCount(0, 'data');
        $this->getJson(self::BASE.'/audit?from='.now()->subDay()->toDateString().'&to='.now()->addDay()->toDateString())->assertJsonCount(count($ids), 'data');

        $this->getJson(self::BASE.'/audit?event=no_such_event')->assertOk()->assertJsonCount(0, 'data');
        $this->getJson(self::BASE.'/audit?event='.urlencode('Bad Event!'))->assertStatus(422)->assertJsonPath('error.details.codes.event.0', 'invalid_format');
        $this->getJson(self::BASE.'/audit?from=2026-13-40')->assertStatus(422);

        $page = $this->getJson(self::BASE.'/audit?per_page=1')->assertJsonCount(1, 'data');
        $next = $this->getJson(self::BASE.'/audit?per_page=1&cursor='.$page->json('meta.next_cursor'))->assertJsonCount(1, 'data');
        $this->assertSame($ids[1], $next->json('data.0.id'));
    }

    public function test_chain_check_reports_intact_and_broken_chains(): void
    {
        $this->postJson("/api/v1/dc/consents/{$this->consentId}/preview", [], $this->headers())->assertOk();
        $total = ConsentEvent::query()->where('consent_id', $this->consentId)->count();

        $admin = $this->signInAdmin();
        $this->getJson(self::BASE.'/audit/chain/'.strtolower($this->number))->assertOk()
            ->assertJsonPath('data.ok', true)->assertJsonPath('data.events', $total)->assertJsonPath('data.checked', $total)
            ->assertJsonPath('data.first_break_id', null)->assertJsonPath('data.consent_number', $this->number);

        $preview = ConsentEvent::query()->where('consent_id', $this->consentId)->where('event', 'preview_opened')->sole();
        DB::statement('ALTER TABLE consent_events DISABLE TRIGGER consent_events_no_update_delete');
        DB::table('consent_events')->where('id', $preview->id)->update(['metadata' => json_encode(['revision_no' => 9])]);
        DB::statement('ALTER TABLE consent_events ENABLE TRIGGER consent_events_no_update_delete');

        $this->getJson(self::BASE.'/audit/chain/'.$this->number)->assertOk()
            ->assertJsonPath('data.ok', false)->assertJsonPath('data.first_break_id', $preview->id)->assertJsonPath('data.reason', 'hash_mismatch');

        $this->getJson(self::BASE.'/audit/chain/DC-0000-999999')->assertNotFound()->assertJsonPath('error.code', 'not_found');

        $log = AuditLog::query()->where('action', 'dc.admin.viewed')->where('metadata->view', 'audit_chain')->latest('id')->firstOrFail();
        $this->assertSame([$admin->id, 'ConsentRecord', $this->consentId, ['view' => 'audit_chain']], [$log->actor_id, $log->subject_type, $log->subject_id, $log->metadata]);
    }

    public function test_settings_report_no_signature_provider_and_docgen_status(): void
    {
        Http::fake(['docgen.test/health' => Http::response(['status' => 'ok', 'mode' => 'docgen', 'tesseract' => '5.3.4', 'weasyprint' => '63.1'])]);
        $this->signInAdmin();

        $this->getJson(self::BASE.'/settings')->assertOk()->assertExactJson(['data' => [
            'digital_signature_provider' => ['id' => 'none', 'configured' => false],
            'docgen' => ['reachable' => true, 'status' => 'ok', 'version' => null, 'components' => ['tesseract' => '5.3.4', 'weasyprint' => '63.1']],
            'retention' => ['exam_sheet' => 'indefinite'],
        ]]);
        Http::assertSent(fn ($r): bool => $r->url() === 'http://docgen.test/health');

        Http::fake(['docgen.test/health' => fn () => throw new ConnectionException('timed out')]);
        $this->getJson(self::BASE.'/settings')->assertOk()->assertJsonPath('data.docgen.reachable', false)->assertJsonPath('data.docgen.status', null);
    }

    public function test_every_read_is_audited_with_ids_only(): void
    {
        Http::fake(['docgen.test/health' => Http::response(['status' => 'ok'])]);
        $admin = $this->signInAdmin();
        $before = AuditLog::query()->count();

        foreach (['overview', 'clinics', 'audit', 'settings'] as $view) {
            $this->getJson(self::BASE.'/'.$view)->assertOk();
            $log = AuditLog::query()->latest('id')->firstOrFail();
            $this->assertSame(['dc.admin.viewed', $admin->id, 'super_admin', null, ['view' => $view]], [$log->action, $log->actor_id, $log->actor_role, $log->subject_id, $log->metadata], $view);
        }
        $this->getJson(self::BASE.'/audit?consent_number='.$this->number)->assertOk();
        $this->assertSame($before + 5, AuditLog::query()->count());
        // The filter values are not copied into the log.
        $this->assertStringNotContainsString($this->number, (string) json_encode(AuditLog::query()->latest('id')->firstOrFail()->toArray()));
    }

    public function test_admin_marks_a_clinic_as_demo_and_back_audited_once_per_change(): void
    {
        $admin = $this->signInAdmin();
        $this->assertFalse((bool) $this->clinicA->fresh()->is_demo);

        $this->patchJson(self::BASE.'/clinics/'.$this->clinicA->id, ['is_demo' => true])
            ->assertOk()->assertExactJson(['data' => ['id' => $this->clinicA->id, 'is_demo' => true]]);
        $this->assertTrue((bool) $this->clinicA->fresh()->is_demo);
        $log = AuditLog::query()->where('action', 'dc.admin.clinic_demo_changed')->sole();
        $this->assertSame([$admin->id, 'super_admin', $this->clinicA->id, ['is_demo' => true]], [$log->actor_id, $log->actor_role, $log->subject_id, $log->metadata]);

        // The same value again changes nothing and logs nothing.
        $this->patchJson(self::BASE.'/clinics/'.$this->clinicA->id, ['is_demo' => true])->assertOk();
        $this->assertSame(1, AuditLog::query()->where('action', 'dc.admin.clinic_demo_changed')->count());

        $this->patchJson(self::BASE.'/clinics/'.$this->clinicA->id, ['is_demo' => false])->assertOk()->assertJsonPath('data.is_demo', false);
        $this->assertFalse((bool) $this->clinicA->fresh()->is_demo);
        $this->assertSame(2, AuditLog::query()->where('action', 'dc.admin.clinic_demo_changed')->count());

        $this->patchJson(self::BASE.'/clinics/'.$this->clinicA->id, [])->assertUnprocessable();
        $this->patchJson(self::BASE.'/clinics/'.$this->clinicA->id, ['is_demo' => 'maybe'])->assertUnprocessable();
        $this->patchJson(self::BASE.'/clinics/00000000-0000-0000-0000-000000000000', ['is_demo' => true])->assertNotFound();
        $this->getJson(self::BASE.'/clinics')->assertOk()->assertJsonPath('data.0.is_demo', false);
    }

    public function test_oversight_is_for_portal_admins_only(): void
    {
        $paths = ['/overview', '/clinics', '/audit', '/audit/chain/'.$this->number, '/settings'];
        // The doctor's app token never reaches the admin routes.
        foreach ($paths as $path) {
            $this->assertContains($this->getJson(self::BASE.$path)->status(), [401, 403], $path);
        }
        $this->assertContains($this->patchJson(self::BASE.'/clinics/'.$this->clinicA->id, ['is_demo' => true])->status(), [401, 403]);
        // An admin without the session's two-factor step is refused too.
        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'dc-oversight-2fa@dentlegal.test']);
        $admin->assignRole('super_admin');
        $this->app['auth']->forgetGuards();
        Sanctum::actingAs($admin, ['*']);
        foreach ($paths as $path) {
            $this->assertContains($this->getJson(self::BASE.$path)->status(), [401, 403], $path);
        }
        $this->assertContains($this->patchJson(self::BASE.'/clinics/'.$this->clinicA->id, ['is_demo' => true])->status(), [401, 403]);
        $this->assertFalse((bool) $this->clinicA->fresh()->is_demo);
        $this->assertSame(0, AuditLog::query()->where('action', 'dc.admin.viewed')->count());
        $this->assertSame(1, ConsentRecord::query()->count());
    }
}
