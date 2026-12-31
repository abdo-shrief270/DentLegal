<?php

namespace Tests\Feature\Consent;

use App\Modules\Consent\Enums\MembershipRole;
use App\Modules\Consent\Enums\MembershipStatus;
use App\Modules\Consent\Models\Clinic;
use App\Modules\Consent\Models\ClinicMembership;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\User;
use Closure;
use Illuminate\Http\UploadedFile;
use Illuminate\Support\Facades\Storage;
use Tests\TestCase;

/**
 * docs/dental-consent-api.md §1–3: every clinic route for every kind of caller. Owner and admin manage; a doctor
 * reads members and manages grants on themselves; employees only read the clinic and its branding; another clinic's
 * member and a disabled account get 404 (nothing about the clinic is revealed); a platform admin never reaches /dc.
 */
class ClinicAccessMatrixTest extends TestCase
{
    use ConsentFixtures;

    private const ALL = ['owner', 'admin', 'doctor', 'staff_granted', 'staff_plain', 'outsider', 'disabled', 'platform_admin'];

    private Clinic $clinic;

    /** @var array<string, User> */
    private array $actors = [];

    private User $doctor;

    private ClinicMembership $staffMembership;

    private int $phoneSeq = 0;

    protected function setUp(): void
    {
        parent::setUp();
        Storage::fake('documents');
        $owner = User::factory()->dentist()->create();
        $this->clinic = $this->clinic($owner);
        $admin = User::factory()->dentist()->create();
        $this->member($this->clinic, $admin, MembershipRole::Admin);
        $this->doctor = User::factory()->dentist()->create();
        $this->member($this->clinic, $this->doctor, MembershipRole::Doctor);
        $granted = User::factory()->clinicStaff()->create();
        $this->member($this->clinic, $granted, MembershipRole::Staff);
        $this->grant($this->clinic, $granted, $this->doctor);
        $plain = User::factory()->clinicStaff()->create();
        $this->staffMembership = $this->member($this->clinic, $plain, MembershipRole::Staff);
        $outsider = User::factory()->dentist()->create();
        $this->clinic($outsider);
        $disabled = User::factory()->dentist()->disabled()->create();
        $this->member($this->clinic, $disabled, MembershipRole::Owner);
        $platformAdmin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test']);
        $platformAdmin->assignRole(Role::SuperAdmin->value);

        $this->actors = [
            'owner' => $owner, 'admin' => $admin, 'doctor' => $this->doctor, 'staff_granted' => $granted, 'staff_plain' => $plain,
            'outsider' => $outsider, 'disabled' => $disabled, 'platform_admin' => $platformAdmin,
        ];
    }

    /** @return array<string, array{0: string, 1: Closure(): string, 2: Closure(): array<string, mixed>, 3: array<string, int>}> */
    private function routes(): array
    {
        $c = fn (string $suffix = ''): Closure => fn (): string => "/api/v1/dc/clinics/{$this->clinic->id}{$suffix}";
        $none = fn (): array => [];
        $managers = ['owner' => 200, 'admin' => 200];
        $readers = ['owner' => 200, 'admin' => 200, 'doctor' => 200];
        $members = $readers + ['staff_granted' => 200, 'staff_plain' => 200];
        // A fresh employee to remove on each call.
        $fresh = function (): string {
            $user = User::factory()->clinicStaff()->create();

            return $this->member($this->clinic, $user, MembershipRole::Staff, MembershipStatus::Pending)->id;
        };

        return [
            'list clinics' => ['GET', fn (): string => '/api/v1/dc/clinics', $none, $members + ['outsider' => 200, 'disabled' => 200]],
            'create clinic' => ['POST', fn (): string => '/api/v1/dc/clinics', fn (): array => ['name_ar' => 'عيادة تجريبية'],
                ['owner' => 201, 'admin' => 201, 'doctor' => 201, 'outsider' => 201, 'staff_granted' => 403, 'staff_plain' => 403, 'disabled' => 403]],
            'show clinic' => ['GET', $c(), $none, $members],
            'update clinic' => ['PATCH', $c(), fn (): array => ['city' => 'مكة'], $managers],
            'list members' => ['GET', $c('/members'), $none, $readers],
            'add member' => ['POST', $c('/members'), fn (): array => ['role' => 'staff', 'name' => 'موظف تجريبي', 'phone' => sprintf('05400%05d', ++$this->phoneSeq)], ['owner' => 201, 'admin' => 201]],
            'update member' => ['PATCH', fn (): string => $c('/members/'.$this->staffMembership->id)(), fn (): array => ['status' => 'active'], $managers],
            'remove member' => ['DELETE', fn (): string => $c('/members/'.$fresh())(), $none, ['owner' => 204, 'admin' => 204]],
            'access code' => ['POST', fn (): string => $c('/members/'.$this->staffMembership->id.'/access-code')(), $none, $managers],
            'list grants' => ['GET', $c('/grants'), $none, $readers],
            'put grant' => ['PUT', $c('/grants'), fn (): array => [
                'doctor_user_id' => $this->doctor->id, 'staff_user_id' => $this->staffMembership->user_id, 'permissions' => ['consents.view'],
            ], $readers],
            'show branding' => ['GET', $c('/branding'), $none, $members],
            'update branding' => ['PATCH', $c('/branding'), fn (): array => ['logo_max_height_mm' => 22], $managers],
            'upload logo' => ['POST', $c('/branding/logo'), fn (): array => ['file' => UploadedFile::fake()->createWithContent('logo.png', $this->image(400, 120))], ['owner' => 201, 'admin' => 201]],
            'my context' => ['GET', fn (): string => '/api/v1/dc/me/context', $none, $members + ['outsider' => 200, 'disabled' => 200]],
        ];
    }

    public function test_every_clinic_route_answers_each_kind_of_caller_as_the_contract_says(): void
    {
        foreach ($this->routes() as $name => [$method, $uri, $body, $allowed]) {
            foreach (self::ALL as $who) {
                $this->actAs($this->actors[$who]);
                $response = $this->json($method, $uri(), $body());
                $expected = $allowed[$who] ?? match ($who) {
                    'platform_admin' => 403,
                    'outsider', 'disabled' => 404,
                    default => 403,
                };
                $this->assertSame($expected, $response->status(), "{$name} as {$who}: ".$response->getContent());
                if ($expected === 404) {
                    $response->assertJsonPath('error.code', 'not_found');
                }
                if ($expected === 403 && in_array($who, ['owner', 'admin', 'doctor', 'staff_granted', 'staff_plain'], true) && ! str_starts_with($name, 'create')) {
                    $response->assertJsonPath('error.code', 'clinic_role_required');
                }
            }
        }
    }

    public function test_another_clinics_member_and_a_missing_clinic_get_the_same_answer(): void
    {
        $this->actAs($this->actors['outsider']);
        $theirs = $this->getJson("/api/v1/dc/clinics/{$this->clinic->id}")->assertNotFound()->json();
        $missing = $this->getJson('/api/v1/dc/clinics/00000000-0000-7000-8000-000000000000')->assertNotFound()->json();
        $this->getJson('/api/v1/dc/clinics/not-a-uuid')->assertNotFound();

        $this->assertSame($theirs, $missing);
        // A member id of this clinic used under another clinic is also missing.
        $own = Clinic::query()->where('created_by', $this->actors['outsider']->id)->firstOrFail();
        $this->patchJson("/api/v1/dc/clinics/{$own->id}/members/{$this->staffMembership->id}", ['status' => 'suspended'])->assertNotFound();
        $this->assertSame(MembershipStatus::Active, $this->staffMembership->refresh()->status);
    }

    public function test_an_employee_needs_no_grant_to_see_their_clinic_but_only_lists_their_own(): void
    {
        $this->actAs($this->actors['staff_plain']);

        $this->getJson('/api/v1/dc/clinics')->assertOk()->assertJsonCount(1, 'data')
            ->assertJsonPath('data.0.id', $this->clinic->id)->assertJsonPath('data.0.my_role', 'staff');
        // Patient work still needs a doctor's grant.
        $this->getJson('/api/v1/dc/entitlement', ['X-Clinic-Id' => $this->clinic->id, 'X-Doctor-Id' => $this->doctor->id])
            ->assertForbidden()->assertJsonPath('error.code', 'grant_required');
    }
}
