<?php

namespace Tests\Feature\Consent;

use App\Modules\Admin\Actions\SetUserActive;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\Patient;
use App\Modules\Consent\Support\TokenAbility;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\User;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** DENTAL_CONSENT_PLAN.md §3.3: a patient is seen only by its doctor, in its clinic, and by employees they granted. */
class PatientIsolationTest extends TestCase
{
    use ConsentFixtures;

    private User $doctor;

    private Clinic $clinic;

    private string $patientId;

    protected function setUp(): void
    {
        parent::setUp();
        $this->doctor = User::factory()->dentist()->create();
        $this->clinic = $this->clinic($this->doctor);
        $this->actingAsDentist($this->doctor);
        $this->patientId = $this->postJson('/api/v1/dc/patients', ['full_name' => 'Isolated Patient', 'national_id' => '1000000017', 'medical_file_no' => 'F-1', 'mobile' => '0500000104'], ['X-Clinic-Id' => $this->clinic->id])
            ->assertCreated()->json('data.id');
        $this->app['auth']->forgetGuards();
    }

    /** @param array<string, string> $headers */
    private function api(string $method, string $uri, array $headers, array $body = []): TestResponse
    {
        return $this->json($method, "/api/v1/dc/patients{$uri}", $body, $headers);
    }

    /**
     * What the caller learns about the patient through each route.
     *
     * @param  array<string, string>  $headers
     * @return array{show: int, search: list<string>, by_id: list<string>, match: ?string}
     */
    private function visibility(array $headers): array
    {
        $show = $this->api('GET', "/{$this->patientId}", $headers);
        $search = $this->api('GET', '/search?q=isolated', $headers);
        $byId = $this->api('GET', '/search?q=1000000017', $headers);
        $match = $this->api('POST', '/match', $headers, ['national_id' => '1000000017']);

        return [
            'show' => $show->status(),
            'search' => $search->status() === 200 ? array_column($search->json('data'), 'id') : [(string) $search->json('error.code')],
            'by_id' => $byId->status() === 200 ? array_column($byId->json('data'), 'id') : [(string) $byId->json('error.code')],
            'match' => $match->status() === 200 ? $match->json('data.national_id_match.id') : (string) $match->json('error.code'),
        ];
    }

    private function staff(?Clinic $clinic = null): User
    {
        $staff = User::factory()->clinicStaff()->create();
        $this->member($clinic ?? $this->clinic, $staff, MembershipRole::Staff);
        Sanctum::actingAs($staff, [TokenAbility::CLINIC_STAFF]);

        return $staff;
    }

    private function asStaffOf(User $doctor): array
    {
        return ['X-Clinic-Id' => $this->clinic->id, 'X-Doctor-Id' => $doctor->id];
    }

    public function test_the_doctor_sees_their_patient(): void
    {
        $this->actingAsDentist($this->doctor);

        $this->assertSame(
            ['show' => 200, 'search' => [$this->patientId], 'by_id' => [$this->patientId], 'match' => $this->patientId],
            $this->visibility(['X-Clinic-Id' => $this->clinic->id]),
        );
    }

    public function test_another_doctor_in_the_same_clinic_sees_nothing_and_may_register_the_same_id(): void
    {
        $other = User::factory()->dentist()->create();
        $this->member($this->clinic, $other, MembershipRole::Doctor);
        $this->actingAsDentist($other);
        $headers = ['X-Clinic-Id' => $this->clinic->id];

        $this->assertSame(['show' => 404, 'search' => [], 'by_id' => [], 'match' => null], $this->visibility($headers));
        // The ID belongs to this doctor's own list; the same person may be another doctor's patient too.
        $this->api('POST', '', $headers, ['full_name' => 'Isolated Patient', 'national_id' => '1000000017', 'medical_file_no' => 'F-1', 'mobile' => '0500000104'])->assertCreated();
        $this->assertSame(2, Patient::query()->count());
    }

    public function test_the_same_doctor_in_another_clinic_sees_nothing(): void
    {
        $second = $this->clinic($this->doctor);
        $this->actingAsDentist($this->doctor);
        $headers = ['X-Clinic-Id' => $second->id];

        $this->assertSame(['show' => 404, 'search' => [], 'by_id' => [], 'match' => null], $this->visibility($headers));
        $this->api('POST', '', $headers, ['full_name' => 'Isolated Patient', 'national_id' => '1000000017', 'mobile' => '0500000104'])->assertCreated();
    }

    public function test_a_clinic_admin_works_as_a_doctor_but_never_sees_another_doctors_patients(): void
    {
        $admin = User::factory()->dentist()->create();
        $this->member($this->clinic, $admin, MembershipRole::Admin);
        $this->actingAsDentist($admin);
        $headers = ['X-Clinic-Id' => $this->clinic->id];

        $this->assertSame(['show' => 404, 'search' => [], 'by_id' => [], 'match' => null], $this->visibility($headers));
        $this->api('POST', '', $headers, ['full_name' => 'Admin Doctor Patient', 'national_id' => '1000000017', 'mobile' => '0500000106'])->assertCreated();
    }

    public function test_staff_with_patients_manage_work_for_the_doctor(): void
    {
        $staff = $this->staff();
        $this->grant($this->clinic, $staff, $this->doctor, [StaffPermission::PatientsManage]);
        $headers = $this->asStaffOf($this->doctor);

        $this->assertSame(['show' => 200, 'search' => [$this->patientId], 'by_id' => [$this->patientId], 'match' => $this->patientId], $this->visibility($headers));
        $id = $this->api('POST', '', $headers, ['full_name' => 'Added By Staff', 'national_id' => '1000000041', 'mobile' => '0500000105'])->assertCreated()->json('data.id');

        $patient = Patient::query()->findOrFail($id);
        $this->assertSame([$this->doctor->id, $this->clinic->id, $staff->id], [$patient->doctor_id, $patient->clinic_id, $patient->created_by]);
    }

    public function test_staff_with_consents_view_read_but_cannot_add(): void
    {
        $staff = $this->staff();
        $this->grant($this->clinic, $staff, $this->doctor, [StaffPermission::ConsentsView]);
        $headers = $this->asStaffOf($this->doctor);

        $this->assertSame(['show' => 200, 'search' => [$this->patientId], 'by_id' => [$this->patientId], 'match' => 'grant_required'], $this->visibility($headers));
        $this->api('POST', '', $headers, ['full_name' => 'Refused'])->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        // Refused before validation: an invalid body gets the same answer.
        $this->api('POST', '', $headers, ['national_id' => 'x'])->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $this->assertSame(1, Patient::query()->count());
    }

    public function test_staff_with_other_permissions_only_are_refused(): void
    {
        $staff = $this->staff();
        $this->grant($this->clinic, $staff, $this->doctor, [StaffPermission::ConsentsPrepare, StaffPermission::ConsentsSignSession, StaffPermission::ConsentsDownload]);

        $this->assertSame(
            ['show' => 403, 'search' => ['grant_required'], 'by_id' => ['grant_required'], 'match' => 'grant_required'],
            $this->visibility($this->asStaffOf($this->doctor)),
        );
    }

    public function test_staff_without_a_grant_or_for_another_doctor_are_refused(): void
    {
        $other = User::factory()->dentist()->create();
        $this->member($this->clinic, $other, MembershipRole::Doctor);
        $staff = $this->staff();
        $refused = ['show' => 403, 'search' => ['grant_required'], 'by_id' => ['grant_required'], 'match' => 'grant_required'];

        $this->assertSame($refused, $this->visibility($this->asStaffOf($this->doctor)));

        // Granted by another doctor: that doctor's patients only.
        $this->grant($this->clinic, $staff, $other, [StaffPermission::PatientsManage]);
        $this->assertSame($refused, $this->visibility($this->asStaffOf($this->doctor)));
        $this->assertSame(['show' => 404, 'search' => [], 'by_id' => [], 'match' => null], $this->visibility($this->asStaffOf($other)));
    }

    public function test_staff_of_another_clinic_are_refused(): void
    {
        $elsewhere = $this->clinic($this->doctor);
        $staff = $this->staff($elsewhere);
        $this->grant($elsewhere, $staff, $this->doctor, [StaffPermission::PatientsManage]);

        // Their own clinic: the doctor's patients there, none from this clinic.
        $this->assertSame(['show' => 404, 'search' => [], 'by_id' => [], 'match' => null], $this->visibility(['X-Clinic-Id' => $elsewhere->id, 'X-Doctor-Id' => $this->doctor->id]));
        $this->assertSame(403, $this->api('GET', "/{$this->patientId}", $this->asStaffOf($this->doctor))->status());
    }

    public function test_a_disabled_user_is_signed_out(): void
    {
        $token = $this->doctor->createToken('consent-app', [TokenAbility::DENTIST])->plainTextToken;
        $headers = ['X-Clinic-Id' => $this->clinic->id];
        $this->withToken($token)->getJson("/api/v1/dc/patients/{$this->patientId}", $headers)->assertOk();

        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test']);
        $admin->assignRole(Role::SuperAdmin->value);
        app(SetUserActive::class)($admin, $this->doctor, false);
        $this->app['auth']->forgetGuards();

        $this->withToken($token)->getJson("/api/v1/dc/patients/{$this->patientId}", $headers)->assertUnauthorized();
        $this->withToken($token)->getJson('/api/v1/dc/patients/search?q=isolated', $headers)->assertUnauthorized();
    }

    public function test_an_employee_of_a_disabled_doctor_reads_history_but_adds_no_one(): void
    {
        $staff = $this->staff();
        $this->grant($this->clinic, $staff, $this->doctor, [StaffPermission::PatientsManage]);
        $this->doctor->forceFill(['status' => 'disabled'])->save();
        $headers = $this->asStaffOf($this->doctor);

        $this->api('POST', '', $headers, ['full_name' => 'Refused'])->assertForbidden()->assertJsonPath('error.code', 'entitlement_required');
        $this->api('GET', "/{$this->patientId}", $headers)->assertOk();
    }

    public function test_a_platform_admin_and_a_lawyer_are_refused(): void
    {
        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test']);
        $admin->assignRole(Role::SuperAdmin->value);
        $lawyer = User::factory()->lawyer()->create();

        foreach ([$admin, $lawyer] as $user) {
            foreach ([['dentist'], ['clinic_staff'], ['*']] as $abilities) {
                $this->app['auth']->forgetGuards();
                $token = $user->createToken('t', $abilities)->plainTextToken;
                $this->withToken($token)->getJson("/api/v1/dc/patients/{$this->patientId}", ['X-Clinic-Id' => $this->clinic->id])->assertForbidden();
                $this->withToken($token)->getJson('/api/v1/dc/patients/search?q=isolated', ['X-Clinic-Id' => $this->clinic->id])->assertForbidden();
                $this->withToken($token)->postJson('/api/v1/dc/patients', ['full_name' => 'Refused'], ['X-Clinic-Id' => $this->clinic->id])->assertForbidden();
            }
        }
        $this->app['auth']->forgetGuards();
        $this->withoutToken()->getJson("/api/v1/dc/patients/{$this->patientId}", ['X-Clinic-Id' => $this->clinic->id])->assertUnauthorized();
        $this->assertSame(1, Patient::query()->count());
    }
}
