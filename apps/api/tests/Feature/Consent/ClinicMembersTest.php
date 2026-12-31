<?php

namespace Tests\Feature\Consent;

use App\Modules\Audit\AuditLog;
use App\Modules\Consent\Entitlement\ConsentEntitlement;
use App\Modules\Consent\Entitlement\EntitlementResult;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Consent\Models\StaffGrant;
use App\Modules\Identity\Models\User;
use Tests\TestCase;

/** docs/dental-consent-api.md §1–2: clinics, members and the last-owner guard. Synthetic people only. */
class ClinicMembersTest extends TestCase
{
    use ConsentFixtures;

    public function test_a_doctor_creates_a_clinic_and_becomes_its_owner(): void
    {
        $me = $this->actAs(User::factory()->dentist()->create());

        $id = $this->postJson('/api/v1/dc/clinics', ['name_ar' => 'عيادة الاختبار', 'name_en' => 'Test Clinic', 'city' => 'جدة', 'phone' => '+966 12 000 0000'])
            ->assertCreated()
            ->assertJsonPath('data.my_role', 'owner')->assertJsonPath('data.status', 'active')->assertJsonPath('data.is_demo', false)
            ->assertJsonPath('data.logo_max_height_mm', 20)->assertJsonPath('data.active_logo', null)
            ->json('data.id');

        $this->assertDatabaseHas('clinic_memberships', ['clinic_id' => $id, 'user_id' => $me->id, 'role' => 'owner', 'status' => 'active']);
        $this->assertDatabaseHas('audit_logs', ['action' => 'dc.clinic.created', 'subject_id' => $id]);
        $this->getJson("/api/v1/dc/clinics/{$id}")->assertOk()->assertJsonPath('data.name_en', 'Test Clinic');
        $this->getJson('/api/v1/dc/clinics')->assertOk()->assertJsonCount(1, 'data');

        $this->postJson('/api/v1/dc/clinics', ['name_en' => 'No Arabic name'])->assertUnprocessable()->assertJsonPath('error.code', 'validation_failed');
    }

    public function test_creating_a_clinic_needs_the_entitlement_but_reading_does_not(): void
    {
        $me = $this->actAs(User::factory()->dentist()->create());
        $clinic = $this->clinic($me);
        $this->app->instance(ConsentEntitlement::class, new class implements ConsentEntitlement
        {
            public function allows(User $doctor): EntitlementResult
            {
                return EntitlementResult::deny('subscription_expired');
            }
        });

        $this->postJson('/api/v1/dc/clinics', ['name_ar' => 'عيادة'])->assertForbidden()->assertJsonPath('error.code', 'entitlement_required');
        $this->getJson("/api/v1/dc/clinics/{$clinic->id}")->assertOk();
    }

    public function test_owner_and_admin_update_the_clinic_within_the_rules(): void
    {
        $owner = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $this->actAs($owner);

        $this->patchJson("/api/v1/dc/clinics/{$clinic->id}", ['name_en' => 'Renamed', 'logo_max_height_mm' => 30, 'status' => 'archived'])->assertOk()
            ->assertJsonPath('data.name_en', 'Renamed')->assertJsonPath('data.logo_max_height_mm', 30)->assertJsonPath('data.status', 'archived');
        foreach ([['logo_max_height_mm' => 11], ['logo_max_height_mm' => 31], ['status' => 'deleted'], ['name_ar' => '']] as $bad) {
            $this->patchJson("/api/v1/dc/clinics/{$clinic->id}", $bad)->assertUnprocessable();
        }
        $log = AuditLog::query()->where('action', 'dc.clinic.updated')->firstOrFail();
        $this->assertSame(['fields' => ['name_en', 'logo_max_height_mm', 'status']], $log->metadata);
    }

    public function test_a_doctor_is_added_by_their_dentlegal_login(): void
    {
        $owner = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $doctor = User::factory()->dentist()->create(['email' => 'doctor.two@example.com']);
        $this->actAs($owner);

        $member = $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members", ['role' => 'doctor', 'login' => 'Doctor.Two@example.com'])->assertCreated()
            ->assertJsonPath('data.role', 'doctor')->assertJsonPath('data.status', 'active')->assertJsonPath('data.invited_by', $owner->id)
            ->assertJsonPath('data.user.id', $doctor->id)->assertJsonPath('data.user.email', 'd***@example.com')
            ->assertJsonPath('data.user.phone_last4', substr((string) $doctor->phone_e164, -4))
            ->json('data');
        $this->assertArrayNotHasKey('phone', $member['user']);

        // By phone, as admin.
        $admin = User::factory()->dentist()->create();
        $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members", ['role' => 'admin', 'login' => '0'.substr((string) $admin->phone_e164, 4)])
            ->assertCreated()->assertJsonPath('data.role', 'admin');

        // Not a dentist, a disabled dentist, unknown, already a member, or the owner role: refused.
        $staff = User::factory()->clinicStaff()->create();
        $disabled = User::factory()->dentist()->disabled()->create();
        // Each refusal carries a code, so the app doesn't have to read the message.
        $refusals = [[$staff->phone_e164, 'not_a_dentist'], [$disabled->phone_e164, 'not_found'], ['0559999999', 'not_found'], [$doctor->phone_e164, 'already_member']];
        foreach ($refusals as [$login, $code]) {
            $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members", ['role' => 'doctor', 'login' => $login])
                ->assertUnprocessable()->assertJsonValidationErrors('login')->assertJsonPath('error.details.codes', ['login' => [$code]]);
        }
        $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members", ['role' => 'owner', 'login' => $disabled->phone_e164])
            ->assertUnprocessable()->assertJsonValidationErrors('role');

        $this->getJson("/api/v1/dc/clinics/{$clinic->id}/members")->assertOk()->assertJsonCount(3, 'data');
        $this->assertDatabaseHas('audit_logs', ['action' => 'dc.member.added']);
    }

    public function test_an_employee_is_invited_with_a_one_time_code_stored_only_as_a_hash(): void
    {
        $owner = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $this->actAs($owner);

        $response = $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members", ['role' => 'staff', 'name' => 'موظفة تجريبية', 'phone' => '0540001111'])
            ->assertCreated()->assertJsonPath('data.role', 'staff')->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.user.phone_last4', '1111');
        $code = (string) $response->json('access_code');
        $this->assertMatchesRegularExpression('/^[A-Z2-9]{4}-[A-Z2-9]{4}$/', $code);
        $this->assertEqualsWithDelta(now()->addHours(72)->getTimestamp(), strtotime((string) $response->json('access_code_expires_at')), 5);

        $user = User::query()->where('phone_e164', '+966540001111')->firstOrFail();
        $this->assertTrue($user->hasRole('clinic_staff'));
        $this->assertSame('invited', $user->status->value);
        $this->assertNull($user->password);
        $row = (array) \DB::table('clinic_staff_invites')->first();
        $this->assertNotSame($code, $row['code_hash']);
        $this->assertStringNotContainsString(str_replace('-', '', $code), json_encode($row) ?: '');
        // The audit says what happened to which ids, never who.
        $audit = json_encode(AuditLog::query()->whereIn('action', ['dc.member.invited', 'dc.staff_code.issued'])->pluck('metadata')) ?: '';
        $this->assertStringNotContainsString('540001111', $audit);
        $this->assertStringNotContainsString('موظفة', $audit);
        $this->assertStringNotContainsString($code, $audit);

        // A number that belongs to a doctor can't be invited as an employee, nor can a member be invited twice.
        $doctor = User::factory()->dentist()->create();
        $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members", ['role' => 'staff', 'name' => 'x y', 'phone' => $doctor->phone_e164])
            ->assertUnprocessable()->assertJsonValidationErrors('phone')->assertJsonPath('error.details.codes.phone', ['belongs_to_other_account']);
        $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members", ['role' => 'staff', 'name' => 'x y', 'phone' => '0540001111'])
            ->assertUnprocessable()->assertJsonValidationErrors('phone')->assertJsonPath('error.details.codes.phone', ['already_member']);
        $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members", ['role' => 'staff', 'name' => 'x y', 'phone' => '12345'])
            ->assertUnprocessable()->assertJsonValidationErrors('phone')->assertJsonPath('error.details.codes.phone', ['invalid']);
        // Rule failures get codes too, and generic messages are Arabic.
        $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members", ['role' => 'staff', 'phone' => '0540009999'])
            ->assertUnprocessable()->assertJsonPath('error.details.codes', ['name' => ['required']])
            ->assertJsonPath('error.details.fields.name.0', 'هذا الحقل مطلوب.');
    }

    public function test_an_employee_of_another_clinic_keeps_one_account(): void
    {
        $staff = User::factory()->clinicStaff()->create();
        $first = $this->clinic(User::factory()->dentist()->create());
        $this->member($first, $staff, MembershipRole::Staff);
        $owner = User::factory()->dentist()->create();
        $second = $this->clinic($owner);
        $this->actAs($owner);

        $this->postJson("/api/v1/dc/clinics/{$second->id}/members", ['role' => 'staff', 'name' => 'اسم آخر', 'phone' => $staff->phone_e164])
            ->assertCreated()->assertJsonPath('data.user.id', $staff->id);
        $this->assertSame(1, User::query()->where('phone_e164', $staff->phone_e164)->count());
    }

    public function test_the_clinic_always_keeps_an_active_owner(): void
    {
        $owner = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $ownerMembership = ClinicMembership::query()->where('user_id', $owner->id)->firstOrFail();
        $this->actAs($owner);
        $url = "/api/v1/dc/clinics/{$clinic->id}/members/{$ownerMembership->id}";

        $this->patchJson($url, ['role' => 'doctor'])->assertStatus(409)->assertJsonPath('error.code', 'last_owner');
        $this->patchJson($url, ['status' => 'suspended'])->assertStatus(409)->assertJsonPath('error.code', 'last_owner');
        $this->deleteJson($url)->assertStatus(409)->assertJsonPath('error.code', 'last_owner');
        // A suspended second owner doesn't count.
        $second = User::factory()->dentist()->create();
        $secondMembership = $this->member($clinic, $second, MembershipRole::Owner, MembershipStatus::Suspended);
        $this->patchJson($url, ['role' => 'doctor'])->assertStatus(409);

        $this->patchJson("/api/v1/dc/clinics/{$clinic->id}/members/{$secondMembership->id}", ['status' => 'active'])->assertOk();
        $this->patchJson($url, ['role' => 'doctor'])->assertOk()->assertJsonPath('data.role', 'doctor');
        $this->assertDatabaseHas('audit_logs', ['action' => 'dc.member.updated', 'subject_id' => $ownerMembership->id]);

        // The former owner is now a doctor: no longer a manager.
        $this->getJson("/api/v1/dc/clinics/{$clinic->id}/members")->assertOk();
        $this->patchJson("/api/v1/dc/clinics/{$clinic->id}", ['city' => 'الدمام'])->assertForbidden()->assertJsonPath('error.code', 'clinic_role_required');

        $this->actAs($second);
        $this->deleteJson("/api/v1/dc/clinics/{$clinic->id}/members/{$secondMembership->id}")->assertStatus(409);
    }

    public function test_an_admin_cannot_touch_an_owner_or_make_one(): void
    {
        $owner = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $ownerMembership = ClinicMembership::query()->where('user_id', $owner->id)->firstOrFail();
        $admin = User::factory()->dentist()->create();
        $adminMembership = $this->member($clinic, $admin, MembershipRole::Admin);
        $doctorMembership = $this->member($clinic, User::factory()->dentist()->create(), MembershipRole::Doctor);
        $this->actAs($admin);

        $this->patchJson("/api/v1/dc/clinics/{$clinic->id}/members/{$ownerMembership->id}", ['status' => 'suspended'])->assertForbidden()->assertJsonPath('error.code', 'clinic_role_required');
        $this->deleteJson("/api/v1/dc/clinics/{$clinic->id}/members/{$ownerMembership->id}")->assertForbidden();
        $this->patchJson("/api/v1/dc/clinics/{$clinic->id}/members/{$doctorMembership->id}", ['role' => 'owner'])->assertForbidden();
        $this->patchJson("/api/v1/dc/clinics/{$clinic->id}/members/{$adminMembership->id}", ['role' => 'owner'])->assertForbidden();
        $this->patchJson("/api/v1/dc/clinics/{$clinic->id}/members/{$doctorMembership->id}", ['role' => 'admin'])->assertOk();

        // The owner can make another owner.
        $this->actAs($owner);
        $this->patchJson("/api/v1/dc/clinics/{$clinic->id}/members/{$adminMembership->id}", ['role' => 'owner'])->assertOk()->assertJsonPath('data.role', 'owner');
    }

    public function test_roles_must_fit_the_account(): void
    {
        $owner = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $staff = $this->member($clinic, User::factory()->clinicStaff()->create(), MembershipRole::Staff, MembershipStatus::Pending);
        $doctor = $this->member($clinic, User::factory()->dentist()->create(), MembershipRole::Doctor);
        $this->actAs($owner);

        $this->patchJson("/api/v1/dc/clinics/{$clinic->id}/members/{$staff->id}", ['role' => 'doctor'])->assertUnprocessable()->assertJsonValidationErrors('role');
        $this->patchJson("/api/v1/dc/clinics/{$clinic->id}/members/{$doctor->id}", ['role' => 'staff'])->assertUnprocessable()->assertJsonValidationErrors('role');
        $this->patchJson("/api/v1/dc/clinics/{$clinic->id}/members/{$doctor->id}", ['status' => 'pending'])->assertUnprocessable();
        $this->postJson("/api/v1/dc/clinics/{$clinic->id}/members/{$doctor->id}/access-code")->assertStatus(409);
    }

    public function test_removing_a_member_revokes_the_grants_they_hold_and_gave(): void
    {
        $owner = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $doctor = User::factory()->dentist()->create();
        $doctorMembership = $this->member($clinic, $doctor, MembershipRole::Doctor);
        $staff = User::factory()->clinicStaff()->create();
        $staffMembership = $this->member($clinic, $staff, MembershipRole::Staff);
        $other = User::factory()->clinicStaff()->create();
        $this->member($clinic, $other, MembershipRole::Staff);
        $held = $this->grant($clinic, $staff, $owner);
        $given = $this->grant($clinic, $other, $doctor);
        $untouched = $this->grant($clinic, $other, $owner);
        // The same people in another clinic keep their grants there.
        $elsewhere = $this->clinic($owner);
        $this->member($elsewhere, $staff, MembershipRole::Staff);
        $kept = $this->grant($elsewhere, $staff, $owner);
        $this->actAs($owner);

        $this->deleteJson("/api/v1/dc/clinics/{$clinic->id}/members/{$staffMembership->id}")->assertNoContent();
        $this->deleteJson("/api/v1/dc/clinics/{$clinic->id}/members/{$doctorMembership->id}")->assertNoContent();

        $this->assertNotNull($held->refresh()->revoked_at);
        $this->assertNotNull($given->refresh()->revoked_at);
        $this->assertNull($untouched->refresh()->revoked_at);
        $this->assertNull($kept->refresh()->revoked_at);
        $this->assertDatabaseMissing('clinic_memberships', ['id' => $staffMembership->id]);
        $this->assertEquals(['clinic_id' => $clinic->id, 'role' => 'staff', 'grants_revoked' => 1],
            AuditLog::query()->where('action', 'dc.member.removed')->where('subject_id', $staffMembership->id)->firstOrFail()->metadata);
        $this->assertSame(2, StaffGrant::query()->whereNull('revoked_at')->count());
        $this->assertTrue(Clinic::query()->whereKey($clinic->id)->exists());
    }
}
