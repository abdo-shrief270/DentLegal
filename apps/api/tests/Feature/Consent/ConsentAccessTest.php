<?php

namespace Tests\Feature\Consent;

use App\Modules\Cases\Models\DentalCase;
use App\Modules\Consent\Entitlement\ConsentEntitlement;
use App\Modules\Consent\Entitlement\EntitlementResult;
use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Enums\StaffPermission;
use App\Modules\Consent\Support\ConsentScope;
use App\Modules\Consent\Support\TokenAbility;
use App\Modules\Documents\Models\Document;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Models\User;
use Illuminate\Http\Request;
use Illuminate\Support\Facades\Route;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** DENTAL_CONSENT_PLAN.md §3.3, §3.4 and conflict X4: who reaches /api/v1/dc, as whom, and what stays closed. */
class ConsentAccessTest extends TestCase
{
    use ConsentFixtures;

    private const GROUP = ['api', 'app.version', 'auth:sanctum', 'ability:dentist,clinic_staff', 'role:dentist|clinic_staff', 'throttle:api'];

    protected function setUp(): void
    {
        parent::setUp();
        // Test-only routes: the scope as the middleware resolved it, a route that needs a clinic, and a write route.
        $scope = fn (Request $request) => response()->json(['data' => [
            'user' => ConsentScope::from($request)->user->id,
            'role' => ConsentScope::from($request)->role->value,
            'doctor' => ConsentScope::from($request)->doctorId,
            'clinic' => ConsentScope::from($request)->clinicId,
            'permissions' => array_map(fn (StaffPermission $p) => $p->value, ConsentScope::from($request)->permissions),
            'is_doctor' => ConsentScope::from($request)->isDoctor(),
        ]]);
        Route::middleware([...self::GROUP, 'dc.scope'])->get('/api/v1/dc/_test/scope', $scope);
        Route::middleware([...self::GROUP, 'dc.scope:clinic'])->get('/api/v1/dc/_test/clinic-scope', $scope);
        Route::middleware([...self::GROUP, 'dc.scope', 'dc.entitled'])->post('/api/v1/dc/_test/write', fn () => response()->json(['data' => ['ok' => true]], 201));
    }

    private function actingAsStaff(?User $staff = null): User
    {
        $staff ??= User::factory()->clinicStaff()->create();
        Sanctum::actingAs($staff, [TokenAbility::CLINIC_STAFF]);

        return $staff;
    }

    public function test_an_active_dentist_is_entitled(): void
    {
        $this->actingAsDentist();

        $this->getJson('/api/v1/dc/entitlement')->assertOk()->assertExactJson(['data' => ['allowed' => true, 'entitled' => true, 'reason' => null]]);
        $this->postJson('/api/v1/dc/_test/write')->assertCreated();
    }

    public function test_a_disabled_or_invited_dentist_is_not_entitled(): void
    {
        foreach ([UserStatus::Disabled, UserStatus::Invited] as $status) {
            $this->actingAsDentist(User::factory()->dentist()->create(['status' => $status]));

            $this->getJson('/api/v1/dc/entitlement')->assertOk()->assertExactJson(['data' => ['allowed' => false, 'entitled' => false, 'reason' => 'account_inactive']]);
            $this->postJson('/api/v1/dc/_test/write')->assertForbidden()
                ->assertJsonPath('error.code', 'entitlement_required')->assertJsonPath('error.details.reason', 'account_inactive');
        }
    }

    public function test_the_entitlement_is_the_acting_doctors_not_the_employees(): void
    {
        $doctor = User::factory()->dentist()->create();
        $clinic = $this->clinic($doctor);
        $staff = $this->actingAsStaff();
        $this->member($clinic, $staff, MembershipRole::Staff);
        $this->grant($clinic, $staff, $doctor);
        $headers = ['X-Clinic-Id' => $clinic->id, 'X-Doctor-Id' => $doctor->id];

        $this->getJson('/api/v1/dc/entitlement', $headers)->assertOk()->assertJsonPath('data.allowed', true);

        $doctor->forceFill(['status' => UserStatus::Disabled])->save();
        $this->getJson('/api/v1/dc/entitlement', $headers)->assertOk()->assertJsonPath('data.allowed', false);
        $this->postJson('/api/v1/dc/_test/write', [], $headers)->assertForbidden()->assertJsonPath('error.code', 'entitlement_required');
    }

    public function test_a_denying_entitlement_blocks_writes_and_leaves_reads_open(): void
    {
        $this->app->instance(ConsentEntitlement::class, new class implements ConsentEntitlement
        {
            public function allows(User $doctor): EntitlementResult
            {
                return EntitlementResult::deny('subscription_expired');
            }
        });
        $this->actingAsDentist();

        $this->postJson('/api/v1/dc/_test/write')->assertForbidden()
            ->assertJsonPath('error.code', 'entitlement_required')->assertJsonPath('error.details.reason', 'subscription_expired');
        $this->getJson('/api/v1/dc/entitlement')->assertOk()->assertExactJson(['data' => ['allowed' => false, 'entitled' => false, 'reason' => 'subscription_expired']]);
        $this->getJson('/api/v1/dc/_test/scope')->assertOk();
    }

    public function test_a_dentist_needs_no_clinic_where_the_route_does_not_ask_for_one(): void
    {
        $me = $this->actingAsDentist();

        $this->getJson('/api/v1/dc/_test/scope')->assertOk()->assertJson(['data' => [
            'user' => $me->id, 'role' => 'dentist', 'doctor' => $me->id, 'clinic' => null, 'is_doctor' => true,
        ]])->assertJsonCount(count(StaffPermission::cases()), 'data.permissions');

        $this->getJson('/api/v1/dc/_test/clinic-scope')->assertForbidden()->assertJsonPath('error.code', 'clinic_membership_required');
    }

    public function test_a_dentist_acts_in_a_clinic_they_belong_to(): void
    {
        $me = $this->actingAsDentist();
        $own = $this->clinic($me);
        $joined = $this->clinic(User::factory()->dentist()->create());
        $this->member($joined, $me, MembershipRole::Doctor);

        foreach ([$own, $joined] as $clinic) {
            $this->getJson('/api/v1/dc/_test/clinic-scope', ['X-Clinic-Id' => $clinic->id])->assertOk()
                ->assertJsonPath('data.clinic', $clinic->id)->assertJsonPath('data.doctor', $me->id);
        }
    }

    public function test_a_dentist_is_refused_in_a_clinic_they_do_not_belong_to(): void
    {
        $me = $this->actingAsDentist();
        $other = $this->clinic(User::factory()->dentist()->create());
        $asAdmin = $this->clinic(User::factory()->dentist()->create());
        $this->member($asAdmin, $me, MembershipRole::Admin); // an admin dentist works as a doctor there too

        $this->getJson('/api/v1/dc/_test/clinic-scope', ['X-Clinic-Id' => $asAdmin->id])->assertOk()->assertJsonPath('data.doctor', $me->id);
        foreach ([$other->id, '00000000-0000-7000-8000-000000000000', 'not-a-uuid'] as $i => $clinicId) {
            $this->getJson('/api/v1/dc/_test/clinic-scope', ['X-Clinic-Id' => $clinicId])->assertForbidden()->assertJsonPath('error.code', 'clinic_membership_required');
            if ($i < 2) {
                $this->getJson('/api/v1/dc/_test/scope', ['X-Clinic-Id' => $clinicId])->assertForbidden()->assertJsonPath('error.code', 'clinic_membership_required');
            }
        }
    }

    public function test_a_suspended_membership_is_refused(): void
    {
        $me = $this->actingAsDentist();
        $clinic = $this->clinic(User::factory()->dentist()->create());
        $this->member($clinic, $me, MembershipRole::Doctor, MembershipStatus::Suspended);

        $this->getJson('/api/v1/dc/_test/scope', ['X-Clinic-Id' => $clinic->id])->assertForbidden()->assertJsonPath('error.code', 'clinic_membership_required');
    }

    public function test_staff_act_for_a_doctor_who_granted_it(): void
    {
        $doctor = User::factory()->dentist()->create();
        $clinic = $this->clinic($doctor);
        $staff = $this->actingAsStaff();
        $this->member($clinic, $staff, MembershipRole::Staff);
        $this->grant($clinic, $staff, $doctor, [StaffPermission::PatientsManage, StaffPermission::ConsentsPrepare]);

        $this->getJson('/api/v1/dc/_test/clinic-scope', ['X-Clinic-Id' => $clinic->id, 'X-Doctor-Id' => $doctor->id])->assertOk()->assertExactJson(['data' => [
            'user' => $staff->id, 'role' => 'clinic_staff', 'doctor' => $doctor->id, 'clinic' => $clinic->id,
            'permissions' => ['patients.manage', 'consents.prepare'], 'is_doctor' => false,
        ]]);
    }

    public function test_staff_without_a_grant_are_refused(): void
    {
        $doctor = User::factory()->dentist()->create();
        $otherDoctor = User::factory()->dentist()->create();
        $clinic = $this->clinic($doctor);
        $this->member($clinic, $otherDoctor, MembershipRole::Doctor);
        $staff = $this->actingAsStaff();
        $this->member($clinic, $staff, MembershipRole::Staff);
        $grant = $this->grant($clinic, $staff, $doctor);
        $for = fn (?User $d) => $this->getJson('/api/v1/dc/_test/scope', ['X-Clinic-Id' => $clinic->id] + ($d ? ['X-Doctor-Id' => $d->id] : []));

        $for($doctor)->assertOk();
        // Another doctor of the same clinic, and no doctor named at all.
        $for($otherDoctor)->assertForbidden()->assertJsonPath('error.code', 'grant_required');
        $for(null)->assertForbidden()->assertJsonPath('error.code', 'grant_required');

        // The grant of one clinic is worth nothing in another.
        $second = $this->clinic($doctor);
        $this->member($second, $staff, MembershipRole::Staff);
        $this->getJson('/api/v1/dc/_test/scope', ['X-Clinic-Id' => $second->id, 'X-Doctor-Id' => $doctor->id])->assertForbidden()->assertJsonPath('error.code', 'grant_required');

        $grant->forceFill(['revoked_at' => now()])->save();
        $for($doctor)->assertForbidden()->assertJsonPath('error.code', 'grant_required');
    }

    public function test_a_grant_ends_with_the_doctors_or_the_employees_membership(): void
    {
        $owner = User::factory()->dentist()->create();
        $doctor = User::factory()->dentist()->create();
        $clinic = $this->clinic($owner);
        $doctorMembership = $this->member($clinic, $doctor, MembershipRole::Doctor);
        $staff = $this->actingAsStaff();
        $staffMembership = $this->member($clinic, $staff, MembershipRole::Staff);
        $this->grant($clinic, $staff, $doctor);
        $headers = ['X-Clinic-Id' => $clinic->id, 'X-Doctor-Id' => $doctor->id];
        $this->getJson('/api/v1/dc/_test/scope', $headers)->assertOk();

        $doctorMembership->update(['status' => MembershipStatus::Suspended]);
        $this->getJson('/api/v1/dc/_test/scope', $headers)->assertForbidden()->assertJsonPath('error.code', 'grant_required');

        $doctorMembership->update(['status' => MembershipStatus::Active]);
        $staffMembership->update(['status' => MembershipStatus::Suspended]);
        $this->getJson('/api/v1/dc/_test/scope', $headers)->assertForbidden()->assertJsonPath('error.code', 'clinic_membership_required');
        // An employee always names the clinic.
        $this->getJson('/api/v1/dc/_test/scope', ['X-Doctor-Id' => $doctor->id])->assertForbidden()->assertJsonPath('error.code', 'clinic_membership_required');
    }

    public function test_lawyers_admins_and_guests_are_refused_by_the_group(): void
    {
        $this->getJson('/api/v1/dc/entitlement')->assertUnauthorized()->assertJsonPath('error.code', 'unauthenticated');

        $lawyer = User::factory()->lawyer()->create();
        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test']);
        $admin->assignRole(Role::SuperAdmin->value);
        foreach ([$lawyer, $admin] as $user) {
            // Whatever abilities the token claims, the role decides.
            foreach ([['dentist'], ['clinic_staff'], ['*']] as $abilities) {
                $this->app['auth']->forgetGuards();
                $token = $user->createToken('t', $abilities)->plainTextToken;
                $this->withToken($token)->getJson('/api/v1/dc/entitlement')->assertForbidden();
            }
        }
    }

    public function test_the_token_ability_must_match_the_role(): void
    {
        // A token without either ability.
        $dentist = User::factory()->dentist()->create();
        $this->withToken($dentist->createToken('t', ['something-else'])->plainTextToken)->getJson('/api/v1/dc/entitlement')->assertForbidden();

        // An employee holding a doctor's ability, and a doctor's account behind an employee token.
        $this->app['auth']->forgetGuards();
        $staff = User::factory()->clinicStaff()->create();
        $this->withToken($staff->createToken('t', ['dentist'])->plainTextToken)->getJson('/api/v1/dc/_test/scope')->assertForbidden();
        $this->app['auth']->forgetGuards();
        $this->withToken($dentist->createToken('t', ['clinic_staff'])->plainTextToken)->getJson('/api/v1/dc/_test/scope')->assertForbidden();
    }

    /** X4: an employee token never reaches a DentLegal route, whoever holds it. */
    public function test_a_clinic_staff_token_is_refused_by_every_dentist_route_group(): void
    {
        // Route bindings resolve before the ability check, so the document and the case must exist to reach it.
        $case = DentalCase::factory()->create();
        $document = Document::query()->create([
            'case_id' => $case->id, 'kind' => 'other', 'original_name' => 'synthetic.pdf', 'mime' => 'application/pdf', 'size_bytes' => 10,
            'storage_key' => 'documents/test/synthetic.bin', 'wrapped_key' => 'v1:test', 'sha256' => hash('sha256', 'synthetic'),
        ]);
        $routes = [
            'me' => ['GET', '/api/v1/me'],
            'credits' => ['GET', '/api/v1/me/credits'],
            'consultations' => ['GET', '/api/v1/consultations'],
            'cases' => ['GET', '/api/v1/cases'],
            'documents' => ['GET', "/api/v1/documents/{$document->id}/view-url"],
            'case' => ['GET', "/api/v1/cases/{$case->id}"],
            'feedback' => ['POST', '/api/v1/feedback'],
            'ratings' => ['POST', '/api/v1/ratings'],
            'knowledge' => ['GET', '/api/v1/knowledge/chunks/1'],
            'logout' => ['POST', '/api/v1/auth/logout'],
        ];
        $holders = ['employee' => User::factory()->clinicStaff()->create(), 'dentist' => User::factory()->dentist()->create()];

        foreach ($holders as $who => $user) {
            $token = $user->createToken('consent-app', [TokenAbility::CLINIC_STAFF])->plainTextToken;
            foreach ($routes as $group => [$method, $uri]) {
                $this->app['auth']->forgetGuards();
                $response = $this->withToken($token)->json($method, $uri);
                $this->assertSame(403, $response->status(), "{$group} must refuse a clinic_staff token held by the {$who}");
            }
        }

        // The same employee token works where it belongs, so the refusals above are about the route groups.
        $doctor = $holders['dentist'];
        $clinic = $this->clinic($doctor);
        $this->member($clinic, $holders['employee'], MembershipRole::Staff);
        $this->grant($clinic, $holders['employee'], $doctor);
        $this->app['auth']->forgetGuards();
        $this->withToken($holders['employee']->createToken('consent-app', [TokenAbility::CLINIC_STAFF])->plainTextToken)
            ->getJson('/api/v1/dc/entitlement', ['X-Clinic-Id' => $clinic->id, 'X-Doctor-Id' => $doctor->id])->assertOk();
    }

    public function test_the_staff_role_is_seeded_and_reported(): void
    {
        $staff = User::factory()->clinicStaff()->create();

        $this->assertSame(Role::ClinicStaff, $staff->primaryRole());
        $this->assertSame(Role::Dentist, User::factory()->dentist()->create()->primaryRole());
    }
}
