<?php

namespace Tests\Feature\Partner;

use App\Modules\Audit\AuditLog;
use App\Modules\Identity\Models\User;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

/** Dental Consent's server asks whether a doctor's login and password are right (infrastructure: docs/plans/consent-contract.md §1). */
class DoctorSignInTest extends TestCase
{
    private const SECRET = '0123456789abcdef0123456789abcdef';

    private const PASSWORD = 'Doctor-pass-2026';

    private User $doctor;

    protected function setUp(): void
    {
        parent::setUp();
        config(['dentlegal.consent_program.client_secret' => self::SECRET]);
        $this->doctor = User::factory()->dentist()->create(['email' => 'doctor@dentlegal.test', 'password' => self::PASSWORD]);
    }

    private function signIn(string $login, string $password, string $secret = self::SECRET): TestResponse
    {
        return $this->withBasicAuth('consent', $secret)->postJson('/api/v1/partner/sign-in', ['login' => $login, 'password' => $password]);
    }

    public function test_only_the_program_may_ask_and_only_once_it_is_set_up(): void
    {
        $this->postJson('/api/v1/partner/sign-in', ['login' => 'doctor@dentlegal.test', 'password' => self::PASSWORD])->assertUnauthorized();
        $this->signIn('doctor@dentlegal.test', self::PASSWORD, 'wrong')->assertUnauthorized();
        config(['dentlegal.consent_program.client_secret' => null]);
        $this->signIn('doctor@dentlegal.test', self::PASSWORD)->assertNotFound();
    }

    public function test_the_right_password_gives_the_doctors_facts_and_no_token(): void
    {
        foreach ([$this->doctor->phone_e164, 'doctor@dentlegal.test'] as $login) {
            $answer = $this->signIn($login, self::PASSWORD)->assertOk()->assertJsonPath('doctor.id', $this->doctor->id)
                ->assertJsonPath('doctor.name', $this->doctor->name)->assertJsonPath('doctor.active', true);
            $this->assertSame(['doctor'], array_keys($answer->json()));
            $this->assertSame(['id', 'version', 'active', 'name', 'licence_no', 'phone', 'email'], array_keys($answer->json('doctor')));
            $this->assertStringContainsString('no-store', (string) $answer->headers->get('Cache-Control'));
        }
        $this->assertSame(0, $this->doctor->tokens()->count());
        $this->assertGuest('web');
        $log = AuditLog::query()->where('action', 'auth.partner_sign_in')->where('actor_id', $this->doctor->id)->get();
        $this->assertCount(2, $log);
        $this->assertStringNotContainsString(self::PASSWORD, $log->toJson());
    }

    public function test_wrong_details_unknown_disabled_and_other_accounts_look_the_same(): void
    {
        User::factory()->dentist()->disabled()->create(['email' => 'disabled@dentlegal.test', 'password' => self::PASSWORD]);
        User::factory()->clinicStaff()->create(['email' => 'staff@dentlegal.test', 'password' => self::PASSWORD]);
        User::factory()->lawyer()->create(['email' => 'lawyer@dentlegal.test', 'password' => self::PASSWORD]);

        $answers = [];
        foreach ([['doctor@dentlegal.test', 'wrong'], ['nobody@dentlegal.test', 'wrong'], ['disabled@dentlegal.test', self::PASSWORD], ['staff@dentlegal.test', self::PASSWORD], ['lawyer@dentlegal.test', self::PASSWORD]] as [$login, $password]) {
            $answers[] = $this->signIn($login, $password)->assertStatus(422)->assertJsonPath('error.code', 'invalid_credentials')->json('error.message');
        }
        $this->assertCount(1, array_unique($answers));
        $this->signIn('', '')->assertStatus(422)->assertJsonPath('error.code', 'validation_failed');
    }

    public function test_the_lock_out_is_shared_with_the_apps_sign_in(): void
    {
        config(['dentlegal.security.failed_logins_per_account' => 3]);
        for ($i = 1; $i <= 2; $i++) {
            $this->signIn('doctor@dentlegal.test', 'wrong')->assertStatus(422);
        }
        $this->signIn('doctor@dentlegal.test', 'wrong')->assertStatus(429)->assertJsonPath('error.code', 'account_locked')->assertHeader('Retry-After');
        $this->signIn('doctor@dentlegal.test', self::PASSWORD)->assertStatus(429);
        $this->postJson('/api/v1/auth/login', ['login' => 'doctor@dentlegal.test', 'password' => self::PASSWORD, 'device' => ['platform' => 'ios']])
            ->assertStatus(429)->assertJsonPath('error.code', 'account_locked');
    }

    public function test_wrong_passwords_are_not_blamed_on_the_programs_own_server(): void
    {
        config(['dentlegal.security.failed_logins_per_ip' => 2]);
        foreach (['a', 'b', 'c'] as $name) {
            $this->signIn("$name@dentlegal.test", 'wrong')->assertStatus(422);
        }
        $this->assertDatabaseMissing('security_events', ['type' => 'login_failures_ip']);
    }
}
