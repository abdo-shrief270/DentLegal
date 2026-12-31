<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Models\ConsentEvent;
use App\Modules\Consent\Models\ConsentRecord;
use App\Modules\Identity\Models\User;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** DENTAL_CONSENT_PLAN.md §3.3: a consent is seen only by its doctor, in its clinic, and by employees they granted. */
class ConsentIsolationTest extends TestCase
{
    use ConsentRecordFixtures;

    private string $consentId;

    protected function setUp(): void
    {
        parent::setUp();
        $this->setUpConsentWorld();
        $this->consentId = $this->createConsent()->assertCreated()->json('data.id');
    }

    /**
     * What the caller gets from each route: the list ids (or error code), and the status of get, preview and create.
     *
     * @param  array<string, string>  $headers
     * @return array{list: list<string>|string, get: int, preview: int, create: int}
     */
    private function reach(array $headers): array
    {
        $list = $this->getJson('/api/v1/dc/consents', $headers);

        return [
            'list' => $list->status() === 200 ? array_column($list->json('data'), 'id') : (string) $list->json('error.code'),
            'get' => $this->getJson("/api/v1/dc/consents/{$this->consentId}", $headers)->status(),
            'preview' => $this->postJson("/api/v1/dc/consents/{$this->consentId}/preview", [], $headers)->status(),
            'create' => $this->postJson('/api/v1/dc/consents', $this->body(), $headers)->status(),
        ];
    }

    /** @param list<StaffPermission>|null $permissions null: a member without any grant */
    private function staff(?array $permissions): User
    {
        $staff = User::factory()->clinicStaff()->create();
        $this->member($this->clinicA, $staff, MembershipRole::Staff);
        if ($permissions !== null) {
            $this->grant($this->clinicA, $staff, $this->doctor, $permissions);
        }

        return $this->actAs($staff);
    }

    public function test_the_doctor_reaches_everything(): void
    {
        $this->actAs($this->doctor);

        $reach = $this->reach($this->headers());

        $this->assertContains($this->consentId, $reach['list']);
        $this->assertSame([200, 200, 201], [$reach['get'], $reach['preview'], $reach['create']]);
    }

    public function test_another_doctor_in_the_same_clinic_sees_nothing(): void
    {
        $colleague = User::factory()->dentist()->create();
        $this->member($this->clinicA, $colleague, MembershipRole::Doctor);
        $this->actAs($colleague);

        $reach = $this->reach($this->headers());

        $this->assertSame([], $reach['list']);
        $this->assertSame(404, $reach['get']);
        $this->assertSame(404, $reach['preview']);
        $this->assertSame(422, $reach['create']);   // the patient is not theirs
        $this->assertSame(['created'], ConsentEvent::query()->where('consent_id', $this->consentId)->pluck('event')->all());
    }

    public function test_the_same_doctor_in_another_clinic_sees_nothing_of_this_one(): void
    {
        $other = $this->clinic($this->doctor);
        $this->actAs($this->doctor);

        $reach = $this->reach($this->headers($other));

        $this->assertSame(['list' => [], 'get' => 404, 'preview' => 404, 'create' => 422], $reach);
    }

    public function test_a_doctor_of_another_clinic_is_refused_at_the_door(): void
    {
        $outsider = User::factory()->dentist()->create();
        $this->clinic($outsider);
        $this->actAs($outsider);

        $this->assertSame(['list' => 'clinic_membership_required', 'get' => 403, 'preview' => 403, 'create' => 403], $this->reach($this->headers()));
    }

    public function test_staff_with_view_only_read_but_do_not_prepare(): void
    {
        $this->staff([StaffPermission::ConsentsView]);

        $reach = $this->reach($this->headers(forDoctor: $this->doctor));

        $this->assertSame([$this->consentId], $reach['list']);
        $this->assertSame(['get' => 200, 'preview' => 403, 'create' => 403], array_slice($reach, 1));
        $this->postJson('/api/v1/dc/consents', $this->body(), $this->headers(forDoctor: $this->doctor))->assertJsonPath('error.code', 'grant_required');
    }

    public function test_staff_with_prepare_create_and_preview_in_the_doctors_name(): void
    {
        $staff = $this->staff([StaffPermission::ConsentsPrepare, StaffPermission::ConsentsView]);

        $reach = $this->reach($this->headers(forDoctor: $this->doctor));
        $this->assertSame([200, 200, 201], [$reach['get'], $reach['preview'], $reach['create']]);

        $created = ConsentRecord::query()->latest('created_at')->latest('id')->firstOrFail();
        $this->assertSame($this->doctor->id, $created->doctor_id);
        $this->assertSame($staff->id, $created->created_by);
        $this->assertSame($staff->id, $created->identity_confirmed_by);
        $event = ConsentEvent::query()->where('consent_id', $created->id)->sole();
        $this->assertSame(['clinic_staff', $staff->id], [$event->actor_role, $event->actor_id]);
    }

    public function test_staff_with_prepare_only_cannot_list_or_read(): void
    {
        $this->staff([StaffPermission::ConsentsPrepare]);

        $reach = $this->reach($this->headers(forDoctor: $this->doctor));

        $this->assertSame(['list' => 'grant_required', 'get' => 403, 'preview' => 200, 'create' => 201], $reach);
    }

    public function test_staff_without_a_grant_or_with_an_unrelated_one_get_nothing(): void
    {
        $this->staff(null);
        $this->assertSame(['list' => 'grant_required', 'get' => 403, 'preview' => 403, 'create' => 403], $this->reach($this->headers(forDoctor: $this->doctor)));

        $this->staff([StaffPermission::PatientsManage]);
        $this->assertSame(['list' => 'grant_required', 'get' => 403, 'preview' => 403, 'create' => 403], $this->reach($this->headers(forDoctor: $this->doctor)));
    }

    public function test_a_platform_admin_has_no_way_in(): void
    {
        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'dc-admin@dentlegal.test']);
        $admin->assignRole('super_admin');
        $this->app['auth']->forgetGuards();
        Sanctum::actingAs($admin, ['*']);

        $reach = $this->reach($this->headers(forDoctor: $this->doctor));

        $this->assertSame(['get' => 403, 'preview' => 403, 'create' => 403], array_slice($reach, 1));
        $this->assertIsString($reach['list']);
    }
}
