<?php

namespace Tests\Feature\Auth;

use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use Illuminate\Support\Facades\Mail;
use Illuminate\Testing\TestResponse;
use Spatie\Permission\Models\Role;
use Spatie\Permission\PermissionRegistrar;
use Tests\TestCase;

/**
 * Dentist sign-in without SMS or email (decided 6 Dec 2026): the admin issues an activation code, the dentist sets a
 * password in the app, then signs in with phone or email + password. Synthetic people and numbers only.
 */
class PasswordAuthTest extends TestCase
{
    private const DEVICE = ['platform' => 'android', 'name' => 'Pixel test', 'app_version' => '1.0.0 (1)'];

    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();
        config(['mail.default' => 'log', 'dentlegal.sms.driver' => 'log']); // production without providers
        $this->admin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test', 'password' => 'password-123', 'two_factor_confirmed_at' => now()]);
        $this->admin->assignRole('super_admin');
    }

    private function asAdmin(): void
    {
        $this->app['auth']->forgetGuards();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/'])
            ->actingAs($this->admin, 'web')->withSession([DashboardAuthController::PASSED => time()]);
    }

    private function asApp(): void
    {
        $this->app['auth']->forgetGuards();
        $this->flushSession();
        $this->withHeaders(['X-App-Version' => '1.0.0 (1)', 'Authorization' => '']);
    }

    private function invite(string $phone = '0551110001', ?string $email = null): string
    {
        $this->asAdmin();

        return $this->postJson('/api/v1/admin/dentists', array_filter(['name' => 'د. تجريبي', 'phone' => $phone, 'email' => $email]))
            ->assertCreated()->json('data.invite_code');
    }

    private function activate(string $phone, string $code, string $password = 'Dent-pass-2026'): TestResponse
    {
        $this->asApp();

        return $this->postJson('/api/v1/auth/activate', ['phone' => $phone, 'code' => $code, 'password' => $password, 'device' => self::DEVICE]);
    }

    private function login(string $login, string $password = 'Dent-pass-2026'): TestResponse
    {
        $this->asApp();

        return $this->postJson('/api/v1/auth/login', ['login' => $login, 'password' => $password, 'device' => self::DEVICE]);
    }

    public function test_the_web_build_signs_in_as_a_web_device(): void
    {
        $this->activate('0551110003', $this->invite('0551110003'))->assertOk();
        $this->asApp();

        $this->postJson('/api/v1/auth/login', ['login' => '0551110003', 'password' => 'Dent-pass-2026', 'device' => ['platform' => 'web', 'name' => 'Browser']])
            ->assertOk();
        $this->assertDatabaseHas('devices', ['platform' => 'web', 'name' => 'Browser']);

        $this->postJson('/api/v1/auth/login', ['login' => '0551110003', 'password' => 'Dent-pass-2026', 'device' => ['platform' => 'windows']])
            ->assertUnprocessable();
    }

    public function test_an_invited_dentist_activates_with_the_code_and_signs_in_by_phone_or_email(): void
    {
        $code = $this->invite('0551110001', 'Dr.Test@Example.com');

        // The code is bound to its number, used once, and accepts any spacing or case.
        $this->activate('0551110002', $code)->assertStatus(422)->assertJsonPath('error.code', 'activation_invalid');
        $token = $this->activate('+966 55 111 0001', strtolower(str_replace('-', ' ', $code)))->assertOk()
            ->assertJsonPath('data.needs_profile', true)->json('data.token');
        $this->activate('0551110001', $code)->assertStatus(422);
        $this->assertDatabaseHas('users', ['phone_e164' => '+966551110001', 'email' => 'dr.test@example.com']);
        $this->assertDatabaseHas('audit_logs', ['action' => 'invitation.accepted']);

        $this->asApp();
        $this->withToken($token)->getJson('/api/v1/me')->assertOk();

        $this->login('0551110001')->assertOk()->assertJsonPath('data.user.phone', '+966551110001');
        $this->login('+966551110001')->assertOk();
        $this->login('DR.TEST@example.com')->assertOk();
        $this->assertSame(4, User::query()->where('phone_e164', '+966551110001')->firstOrFail()->tokens()->count());
    }

    public function test_wrong_unknown_and_disabled_accounts_get_the_same_answer_and_are_rate_limited(): void
    {
        $this->activate('0551110001', $this->invite())->assertOk();

        $wrong = $this->login('0551110001', 'Wrong-pass-1')->assertStatus(422)->json('error');
        $unknown = $this->login('0559999999')->assertStatus(422)->json('error');
        $this->assertSame($wrong, $unknown);
        $this->login('not a login')->assertStatus(422)->assertJsonPath('error.code', 'invalid_credentials');

        User::query()->where('phone_e164', '+966551110001')->update(['status' => UserStatus::Disabled]);
        $this->assertSame($wrong, $this->login('0551110001')->assertStatus(422)->json('error'));

        User::query()->where('phone_e164', '+966551110001')->update(['status' => UserStatus::Active]);
        for ($i = 0; $i < 8; $i++) {
            $this->login('0551110001', 'Wrong-pass-1');
        }
        $this->login('0551110001')->assertStatus(429); // 10 failures in the hour, even with the right password now
        $this->assertDatabaseHas('audit_logs', ['action' => 'auth.login_failed']);
    }

    public function test_a_new_access_code_resets_the_password_and_signs_out_other_devices(): void
    {
        $old = $this->activate('0551110001', $this->invite())->assertOk()->json('data.token');
        $dentist = User::query()->where('phone_e164', '+966551110001')->firstOrFail();

        $this->asAdmin();
        $first = $this->postJson("/api/v1/admin/users/{$dentist->id}/access-code")->assertOk()->json('data.invite_code');
        $second = $this->postJson("/api/v1/admin/users/{$dentist->id}/access-code")->assertOk()->json('data.invite_code');
        // A reset code is not an invitation to list.
        $this->assertSame(['active'], array_column($this->getJson('/api/v1/admin/dentists')->json('data'), 'status'));

        $this->activate('0551110001', $first, 'New-pass-2027')->assertStatus(422); // replaced by the second code
        $this->activate('0551110001', $second, 'New-pass-2027')->assertOk();
        $this->assertDatabaseHas('audit_logs', ['action' => 'auth.password_reset']);

        $this->asApp();
        $this->withToken($old)->getJson('/api/v1/me')->assertUnauthorized();
        $this->login('0551110001')->assertStatus(422);
        $this->login('0551110001', 'New-pass-2027')->assertOk();
    }

    public function test_invites_without_providers_return_the_secret_and_send_nothing(): void
    {
        Mail::fake();
        $this->asAdmin();
        $lawyer = $this->postJson('/api/v1/admin/lawyers', ['name' => 'أ. محامية', 'email' => 'lawyer@dentlegal.test', 'license_no' => '1/1'])->assertCreated();
        $this->assertMatchesRegularExpression('#/invite/[A-Za-z0-9]{48}$#', $lawyer->json('data.invite_url'));
        Mail::assertNothingOutgoing(); // the log mailer would write the link into the logs

        $this->travel(2)->minutes();
        $resent = $this->postJson("/api/v1/admin/users/{$lawyer->json('data.id')}/resend-invite")->assertOk()->json('data.invite_url');
        $this->assertNotSame($lawyer->json('data.invite_url'), $resent);

        // A taken email can't be given to a new dentist.
        $this->postJson('/api/v1/admin/dentists', ['name' => 'د. مكرر', 'phone' => '0551110009', 'email' => 'admin@dentlegal.test'])->assertStatus(409);
        $this->postJson('/api/v1/admin/dentists', ['name' => 'د. بريد', 'phone' => '0551110009', 'email' => 'not-an-email'])->assertUnprocessable();
    }

    public function test_weak_passwords_are_refused_and_the_sms_code_routes_are_off(): void
    {
        $code = $this->invite();
        $this->activate('0551110001', $code, 'short1')->assertUnprocessable();
        $this->activate('0551110001', $code, 'onlyletterslong')->assertUnprocessable();

        config(['dentlegal.auth.otp_enabled' => false]);
        $this->asApp();
        $this->postJson('/api/v1/auth/otp/request', ['phone' => '0551110001'])->assertNotFound();
        $this->postJson('/api/v1/auth/otp/verify', ['phone' => '0551110001', 'code' => '123456', 'device' => self::DEVICE])->assertNotFound();
    }

    public function test_login_answers_normally_once_the_roles_migration_creates_a_missing_role(): void
    {
        // Production had no `clinic_staff` role (seeders never run there), and every login answered 500.
        Role::query()->where('name', 'clinic_staff')->delete();
        app(PermissionRegistrar::class)->forgetCachedPermissions();
        $this->asApp();
        $this->login('0559990001')->assertStatus(500);

        (require database_path('migrations/2026_12_20_180000_ensure_all_roles_exist.php'))->up();

        $this->login('0559990001')->assertStatus(422)->assertJsonPath('error.code', 'invalid_credentials');
    }
}
