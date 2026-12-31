<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Consent\Models\StaffGrant;
use App\Modules\Identity\Models\User;
use Illuminate\Testing\TestResponse;
use Laravel\Sanctum\PersonalAccessToken;
use Tests\TestCase;

/**
 * docs/dental-consent-api.md §2: an employee's access code end to end, the token each kind of account gets from
 * /auth/login, grants, and the context the app starts from. Synthetic people and numbers only.
 */
class StaffAccessTest extends TestCase
{
    use ConsentFixtures;

    private const DEVICE = ['platform' => 'android', 'name' => 'Tablet test', 'app_version' => '1.0.0 (1)'];

    private const PASSWORD = 'Clinic-pass-2026';

    private function invite(Clinic $clinic, User $by, string $phone = '0540002222'): TestResponse
    {
        $this->actAs($by);

        return $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members", ['role' => 'staff', 'name' => 'موظف تجريبي', 'phone' => $phone])->assertCreated();
    }

    private function activate(string $phone, string $code, string $password = self::PASSWORD, ?string $confirmation = null): TestResponse
    {
        $this->app['auth']->forgetGuards();

        return $this->withHeaders(['Authorization' => ''])->postJson('/api/v1/dc/staff/activate', [
            'phone' => $phone, 'access_code' => $code, 'password' => $password, 'password_confirmation' => $confirmation ?? $password, 'device' => self::DEVICE,
        ]);
    }

    private function login(string $login, string $password = self::PASSWORD): TestResponse
    {
        $this->app['auth']->forgetGuards();

        return $this->withHeaders(['Authorization' => ''])->postJson('/api/v1/auth/login', ['login' => $login, 'password' => $password, 'device' => self::DEVICE]);
    }

    /** @return list<string> */
    private static function abilities(string $plainToken): array
    {
        return PersonalAccessToken::findToken($plainToken)->abilities ?? [];
    }

    public function test_an_employee_activates_with_the_code_and_works_for_the_doctors_who_granted_it(): void
    {
        $owner = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $invite = $this->invite($clinic, $owner);
        $code = (string) $invite->json('access_code');
        $membershipId = (string) $invite->json('data.id');

        // Wrong code, another number, a weak or unconfirmed password: refused, and nothing is used up.
        $this->activate('0540002222', 'AAAA-BBBB')->assertStatus(422)->assertJsonPath('error.code', 'access_code_invalid');
        $this->activate('0540003333', $code)->assertStatus(422)->assertJsonPath('error.code', 'access_code_invalid');
        $this->activate('0540002222', $code, 'short')->assertUnprocessable()->assertJsonValidationErrors('password')
            ->assertJsonPath('error.details.fields.password', ['يجب ألا تقل كلمة المرور عن 10 أحرف.', 'يجب أن تحتوي كلمة المرور على رقم واحد على الأقل.'])
            ->assertJsonPath('error.details.codes.password', ['password_weak']);
        $this->activate('0540002222', $code, '1234567890')->assertUnprocessable()
            ->assertJsonPath('error.details.fields.password', ['يجب أن تحتوي كلمة المرور على حرف واحد على الأقل.']);
        $this->activate('0540002222', $code, self::PASSWORD, 'Other-pass-2026')->assertUnprocessable()->assertJsonValidationErrors('password')
            ->assertJsonPath('error.details.fields.password', ['كلمة المرور وتأكيدها غير متطابقتين.'])->assertJsonPath('error.details.codes.password', ['confirmed']);
        $this->activate('not-a-phone', $code)->assertUnprocessable()->assertJsonPath('error.details.codes.phone', ['invalid']);

        $response = $this->activate('+966 54 000 2222', strtolower(str_replace('-', ' ', $code)))->assertOk()
            ->assertJsonPath('data.user.role', 'clinic_staff')->assertJsonPath('data.needs_profile', false);
        $token = (string) $response->json('data.token');
        $this->assertSame(['clinic_staff'], self::abilities($token));
        $this->assertSame(MembershipStatus::Active, ClinicMembership::query()->findOrFail($membershipId)->status);
        $this->assertDatabaseHas('users', ['phone_e164' => '+966540002222', 'status' => 'active']);
        $this->assertDatabaseHas('audit_logs', ['action' => 'dc.staff.activated', 'subject_id' => $membershipId]);

        // The code works once.
        $this->activate('0540002222', $code)->assertStatus(422)->assertJsonPath('error.code', 'access_code_invalid');

        // The employee token: the clinic is visible, no doctor yet, and DentLegal routes stay closed.
        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/dc/me/context')->assertOk()
            ->assertJsonPath('data.role', 'clinic_staff')->assertJsonPath('data.clinics.0.clinic.id', $clinic->id)
            ->assertJsonPath('data.clinics.0.clinic.my_role', 'staff')->assertJsonPath('data.clinics.0.doctors', []);
        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/me')->assertForbidden();

        // The owner grants; the employee now acts for the owner, with exactly those permissions.
        $staff = User::query()->where('phone_e164', '+966540002222')->firstOrFail();
        $this->actAs($owner);
        $this->putJson("/api/v1/dc/clinics/{$clinic->id}/grants", [
            'doctor_user_id' => $owner->id, 'staff_user_id' => $staff->id, 'permissions' => ['patients.manage', 'consents.view'],
        ])->assertOk()->assertJsonPath('data.permissions', ['patients.manage', 'consents.view'])->assertJsonPath('data.granted_by', $owner->id);
        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/dc/me/context')->assertOk()
            ->assertJsonPath('data.clinics.0.doctors.0.id', $owner->id)->assertJsonPath('data.clinics.0.doctors.0.permissions', ['patients.manage', 'consents.view']);
        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/dc/entitlement', ['X-Clinic-Id' => $clinic->id, 'X-Doctor-Id' => $owner->id])->assertOk();

        // And signs in again with the normal login.
        $this->assertSame(['clinic_staff'], self::abilities((string) $this->login('0540002222')->assertOk()->json('data.token')));

        // The consent app restores the session and signs out through /dc, since /me and /auth/logout are dentist-only.
        $this->app['auth']->forgetGuards();
        $this->withToken($token)->getJson('/api/v1/dc/me')->assertOk()
            ->assertJsonPath('data.role', 'clinic_staff')->assertJsonPath('data.needs_profile', false);
        $this->app['auth']->forgetGuards();
        $this->withToken($token)->postJson('/api/v1/dc/auth/logout')->assertNoContent();
        $this->assertNull(PersonalAccessToken::findToken($token));
        $this->assertDatabaseHas('audit_logs', ['action' => 'auth.logout', 'actor_id' => $staff->id]);
    }

    public function test_a_new_code_replaces_the_old_one_and_codes_expire_after_72_hours(): void
    {
        $owner = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $first = (string) $this->invite($clinic, $owner)->json('access_code');
        $membershipId = (string) ClinicMembership::query()->where('role', 'staff')->value('id');

        $second = $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members/{$membershipId}/access-code")->assertOk()
            ->assertJsonStructure(['data' => ['access_code', 'expires_at']])->json('data.access_code');
        $this->activate('0540002222', $first)->assertStatus(422);

        $this->travel(73)->hours();
        $this->activate('0540002222', (string) $second)->assertStatus(422)->assertJsonPath('error.code', 'access_code_invalid');

        $this->actAs($owner);
        $third = (string) $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members/{$membershipId}/access-code")->assertOk()->json('data.access_code');
        $this->travel(71)->hours();
        $this->activate('0540002222', $third)->assertOk();
    }

    public function test_a_code_resets_a_forgotten_password_only_for_an_employee_of_that_clinic_alone(): void
    {
        $owner = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $old = (string) $this->activate('0540002222', (string) $this->invite($clinic, $owner)->json('access_code'))->assertOk()->json('data.token');
        $membershipId = (string) ClinicMembership::query()->where('role', 'staff')->value('id');

        // Forgotten password: a new code from the clinic, a new password, every other device signed out.
        $this->actAs($owner);
        $code = (string) $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members/{$membershipId}/access-code")->json('data.access_code');
        $this->activate('0540002222', $code, 'Newer-pass-2027')->assertOk();
        $this->assertNull(PersonalAccessToken::findToken($old));
        $this->login('0540002222')->assertStatus(422);
        $this->login('0540002222', 'Newer-pass-2027')->assertOk();

        // Once they also work in a second clinic, that clinic's code needs their current password and changes nothing.
        $otherOwner = User::factory()->dentist()->create();
        $other = $this->clinic($otherOwner);
        $code = (string) $this->invite($other, $otherOwner)->json('access_code');
        $this->activate('0540002222', $code, 'Taken-over-2027')->assertStatus(422)->assertJsonPath('error.code', 'access_code_invalid');
        $this->activate('0540002222', $code, 'Newer-pass-2027')->assertOk();
        $this->assertSame(2, ClinicMembership::query()->where('status', 'active')->where('role', 'staff')->count());
    }

    public function test_a_suspended_or_disabled_employee_cannot_activate(): void
    {
        $owner = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $code = (string) $this->invite($clinic, $owner)->json('access_code');
        $membership = ClinicMembership::query()->with('user')->where('role', 'staff')->firstOrFail();

        $membership->update(['status' => MembershipStatus::Suspended]);
        $this->activate('0540002222', $code)->assertStatus(422);

        $membership->update(['status' => MembershipStatus::Pending]);
        $membership->user->forceFill(['status' => 'disabled'])->save();
        $this->activate('0540002222', $code)->assertStatus(422);
        $this->assertDatabaseHas('audit_logs', ['action' => 'dc.staff.activation_failed']);
    }

    public function test_activation_is_rate_limited_per_phone(): void
    {
        $owner = User::factory()->dentist()->create();
        $code = (string) $this->invite($this->clinic($owner), $owner)->json('access_code');

        for ($i = 0; $i < 10; $i++) {
            $this->activate('0540002222', 'WRNG-CODE')->assertStatus(422);
        }
        $this->activate('0540002222', $code)->assertStatus(429)->assertJsonPath('error.code', 'rate_limited');
    }

    public function test_login_gives_an_employee_a_staff_token_and_a_doctor_exactly_the_doctor_token(): void
    {
        $dentist = User::factory()->dentist()->create(['password' => self::PASSWORD]);
        $staff = User::factory()->clinicStaff()->create(['password' => self::PASSWORD]);
        $invited = User::factory()->clinicStaff()->create(['password' => self::PASSWORD, 'status' => 'invited']);

        $doctorLogin = $this->login((string) $dentist->phone_e164)->assertOk()->assertJsonPath('data.user.role', 'dentist')->assertJsonPath('data.needs_profile', false);
        $this->assertSame(config('dentlegal.tokens.abilities'), self::abilities((string) $doctorLogin->json('data.token')));
        $this->assertSame(['dentist'], self::abilities((string) $doctorLogin->json('data.token')));

        $staffLogin = $this->login((string) $staff->phone_e164)->assertOk()->assertJsonPath('data.user.role', 'clinic_staff')->assertJsonPath('data.needs_profile', false);
        $this->assertSame(['clinic_staff'], self::abilities((string) $staffLogin->json('data.token')));
        $this->assertDatabaseHas('devices', ['user_id' => $staff->id, 'platform' => 'android']);

        // An employee who never activated is like an unknown account.
        $this->login((string) $invited->phone_e164)->assertStatus(422)->assertJsonPath('error.code', 'invalid_credentials');
    }

    public function test_grants_are_managed_by_the_doctor_for_themselves_and_by_managers_for_anyone(): void
    {
        $owner = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $doctor = User::factory()->dentist()->create();
        $this->member($clinic, $doctor, MembershipRole::Doctor);
        $otherDoctor = User::factory()->dentist()->create();
        $this->member($clinic, $otherDoctor, MembershipRole::Doctor);
        $admin = User::factory()->dentist()->create();
        $this->member($clinic, $admin, MembershipRole::Admin);
        $staff = User::factory()->clinicStaff()->create();
        $this->member($clinic, $staff, MembershipRole::Staff);
        $url = "/api/v1/dc/clinics/{$clinic->id}/grants";
        $body = fn (User $d, array $p = ['consents.view']): array => ['doctor_user_id' => $d->id, 'staff_user_id' => $staff->id, 'permissions' => $p];

        $this->actAs($doctor);
        $this->putJson($url, $body($doctor, ['consents.prepare', 'consents.sign_session']))->assertOk();
        $this->putJson($url, $body($otherDoctor))->assertForbidden()->assertJsonPath('error.code', 'clinic_role_required');
        $this->actAs($admin);
        $this->putJson($url, $body($otherDoctor))->assertOk();
        // An admin dentist works as a doctor too, so an employee can be granted their consents.
        $this->putJson($url, $body($admin))->assertOk();

        // The doctor sees only grants on themselves; managers see all.
        $this->actAs($doctor);
        $this->getJson($url)->assertOk()->assertJsonCount(1, 'data')->assertJsonPath('data.0.doctor_user_id', $doctor->id);
        $this->actAs($owner);
        $this->getJson($url)->assertOk()->assertJsonCount(3, 'data');

        // Replacing keeps one grant in force; an empty list revokes it.
        $this->actAs($doctor);
        $this->putJson($url, $body($doctor, ['consents.view', 'consents.download']))->assertOk()->assertJsonPath('data.permissions', ['consents.view', 'consents.download']);
        $this->assertSame(1, StaffGrant::query()->where('doctor_user_id', $doctor->id)->whereNull('revoked_at')->count());
        $this->putJson($url, $body($doctor, []))->assertNoContent();
        $this->putJson($url, $body($doctor, []))->assertNoContent();
        $this->getJson($url)->assertOk()->assertJsonCount(0, 'data');
        $this->assertDatabaseHas('audit_logs', ['action' => 'dc.grant.revoked']);

        // Bad permissions, a doctor as the employee, an outsider as the employee.
        $this->putJson($url, $body($doctor, ['consents.finalize']))->assertUnprocessable();
        $this->putJson($url, $body($doctor, ['consents.view', 'consents.view']))->assertUnprocessable();
        $this->putJson($url, ['doctor_user_id' => $doctor->id, 'staff_user_id' => $otherDoctor->id, 'permissions' => ['consents.view']])
            ->assertUnprocessable()->assertJsonValidationErrors('staff_user_id');
        $stranger = User::factory()->clinicStaff()->create();
        $this->putJson($url, ['doctor_user_id' => $doctor->id, 'staff_user_id' => $stranger->id, 'permissions' => ['consents.view']])
            ->assertUnprocessable()->assertJsonValidationErrors('staff_user_id');

        // Employees never manage grants, even granted ones.
        $this->grant($clinic, $staff, $owner, StaffPermission::cases());
        $this->actAs($staff);
        $this->getJson($url)->assertForbidden()->assertJsonPath('error.code', 'clinic_role_required');
        $this->putJson($url, $body($owner))->assertForbidden();
    }

    public function test_the_context_lists_where_each_caller_can_work(): void
    {
        $me = $this->actAs(User::factory()->dentist()->create());
        $own = $this->clinic($me);
        $managed = $this->clinic(User::factory()->dentist()->create());
        $this->member($managed, $me, MembershipRole::Admin);
        $suspended = $this->clinic(User::factory()->dentist()->create());
        $this->member($suspended, $me, MembershipRole::Doctor, MembershipStatus::Suspended);

        // No headers needed, and bogus ones are ignored.
        $clinics = $this->getJson('/api/v1/dc/me/context', ['X-Clinic-Id' => 'nonsense', 'X-Doctor-Id' => $suspended->id])->assertOk()
            ->assertJsonPath('data.role', 'dentist')->assertJsonCount(2, 'data.clinics')->json('data.clinics');
        $byId = collect($clinics)->keyBy('clinic.id');
        $this->assertSame([['id' => $me->id, 'name' => $me->name, 'permissions' => array_map(fn ($p) => $p->value, StaffPermission::cases())]], $byId[$own->id]['doctors']);
        // An admin manages the clinic and works there as a doctor too.
        $this->assertSame([['id' => $me->id, 'name' => $me->name, 'permissions' => array_map(fn ($p) => $p->value, StaffPermission::cases())]], $byId[$managed->id]['doctors']);
        $this->assertSame('admin', $byId[$managed->id]['clinic']['my_role']);

        // An employee sees a doctor only while the grant is in force and the doctor still acts as one.
        $doctor = User::factory()->dentist()->create();
        $doctorMembership = $this->member($own, $doctor, MembershipRole::Doctor);
        $staff = User::factory()->clinicStaff()->create();
        $this->member($own, $staff, MembershipRole::Staff);
        $this->grant($own, $staff, $me, [StaffPermission::ConsentsView]);
        $grant = $this->grant($own, $staff, $doctor, [StaffPermission::PatientsManage]);
        $this->actAs($staff);
        $this->getJson('/api/v1/dc/me/context')->assertOk()->assertJsonCount(2, 'data.clinics.0.doctors');
        $doctorMembership->update(['status' => MembershipStatus::Suspended]);
        $this->getJson('/api/v1/dc/me/context')->assertOk()->assertJsonCount(1, 'data.clinics.0.doctors')->assertJsonPath('data.clinics.0.doctors.0.id', $me->id);
        $doctorMembership->update(['status' => MembershipStatus::Active]);
        $grant->forceFill(['revoked_at' => now()])->save();
        $this->getJson('/api/v1/dc/me/context')->assertOk()->assertJsonCount(1, 'data.clinics.0.doctors');
    }
}
