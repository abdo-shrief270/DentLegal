<?php

namespace Tests\Feature\Partner;

use App\Modules\Audit\AuditLog;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Models\User;
use App\Modules\Partner\SignInCodes;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

/** A doctor signs in on DentLegal's page for Dental Consent (infrastructure: docs/plans/consent-contract.md §1). */
class SignInPageTest extends TestCase
{
    private const SECRET = '0123456789abcdef0123456789abcdef';

    private const BACK = 'sa.dentlegal.consent://signed-in';

    private const VERIFIER = 'a-secret-that-the-app-made-and-kept-for-itself-0001';

    private const PASSWORD = 'Doctor-pass-2026';

    private User $doctor;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withHeaders(['Accept' => 'text/html']);
        config(['dentlegal.consent_program' => ['client_secret' => self::SECRET, 'redirect_uris' => 'https://consent.example.test/back, '.self::BACK]]);
        $this->doctor = User::factory()->dentist()->create(['email' => 'doctor@dentlegal.test', 'password' => self::PASSWORD]);
    }

    /**
     * @param  array<string, string|null>  $change
     * @return array<string, string>
     */
    private function params(array $change = []): array
    {
        return array_filter([
            'response_type' => 'code', 'client_id' => 'consent', 'redirect_uri' => self::BACK, 'state' => 'state-0123456789abcdef',
            'code_challenge' => SignInCodes::challenge(self::VERIFIER), 'code_challenge_method' => 'S256', ...$change,
        ], fn ($v): bool => $v !== null);
    }

    /** @param array<string, string|null> $change */
    private function open(array $change = []): TestResponse
    {
        return $this->get('/oauth/authorize?'.http_build_query($this->params($change)));
    }

    /** @param array<string, string|null> $change */
    private function signIn(string $login, string $password, array $change = []): TestResponse
    {
        return $this->post('/oauth/authorize', [...$this->params($change), 'login' => $login, 'password' => $password]);
    }

    private function codeFrom(TestResponse $response): string
    {
        $response->assertRedirect();
        parse_str((string) parse_url((string) $response->headers->get('Location'), PHP_URL_QUERY), $query);
        $this->assertSame('state-0123456789abcdef', $query['state']);
        $this->assertArrayHasKey('code', $query);

        return $query['code'];
    }

    /** @param array<string, string> $change */
    private function exchange(string $code, array $change = [], string $secret = self::SECRET): TestResponse
    {
        return $this->withBasicAuth('consent', $secret)->postJson('/api/v1/partner/token', [
            'grant_type' => 'authorization_code', 'code' => $code, 'redirect_uri' => self::BACK, 'code_verifier' => self::VERIFIER, ...$change,
        ]);
    }

    public function test_the_page_does_not_exist_until_the_program_is_set_up(): void
    {
        foreach (['client_secret', 'redirect_uris'] as $missing) {
            $all = config('dentlegal.consent_program');
            config(["dentlegal.consent_program.$missing" => '']);
            $this->open()->assertNotFound();
            $this->signIn('doctor@dentlegal.test', self::PASSWORD)->assertNotFound();
            config(['dentlegal.consent_program' => $all]);
        }
        config(['dentlegal.consent_program.client_secret' => null]);
        $this->exchange('x')->assertNotFound();
    }

    public function test_a_doctor_signs_in_and_the_program_gets_the_facts_and_no_token(): void
    {
        $this->open()->assertOk()->assertSee('للمتابعة إلى')->assertSee('dir="rtl"', false);
        $code = $this->codeFrom($this->signIn($this->doctor->phone_e164, self::PASSWORD));

        $answer = $this->exchange($code)->assertOk()->assertJsonPath('doctor.id', $this->doctor->id)
            ->assertJsonPath('doctor.name', $this->doctor->name)->assertJsonPath('doctor.active', true);
        $this->assertSame(['doctor'], array_keys($answer->json()));
        $this->assertSame(['id', 'version', 'active', 'name', 'licence_no', 'phone', 'email'], array_keys($answer->json('doctor')));

        $this->assertSame(0, $this->doctor->tokens()->count());
        $this->assertGuest('web');
        $this->assertSame(1, AuditLog::query()->where('action', 'auth.partner_sign_in')->where('actor_id', $this->doctor->id)->count());
    }

    public function test_a_code_works_once_for_a_minute_and_only_with_its_secret_and_address(): void
    {
        $new = fn (): string => $this->codeFrom($this->signIn('doctor@dentlegal.test', self::PASSWORD));

        $code = $new();
        $this->exchange($code)->assertOk();
        $this->exchange($code)->assertStatus(400)->assertJsonPath('error.code', 'invalid_grant');

        $code = $new();
        $this->exchange($code, ['code_verifier' => str_repeat('x', 50)])->assertStatus(400);
        $this->exchange($code)->assertStatus(400); // a wrong try burns it

        $this->exchange($new(), ['redirect_uri' => 'https://consent.example.test/back'])->assertStatus(400);
        $this->exchange($new(), ['grant_type' => 'password'])->assertUnprocessable();
        $this->exchange($new(), secret: 'wrong')->assertUnauthorized();

        $code = $new();
        $this->travel(61)->seconds();
        $this->exchange($code)->assertStatus(400);

        $code = $new();
        $this->doctor->forceFill(['status' => UserStatus::Disabled])->save();
        $this->exchange($code)->assertStatus(400);
    }

    public function test_nobody_is_sent_to_an_address_that_is_not_registered(): void
    {
        $bad = [
            ['redirect_uri' => 'https://evil.example.test/'], ['redirect_uri' => self::BACK.'.evil'], ['redirect_uri' => 'https://consent.example.test/back/../x'],
            ['redirect_uri' => null], ['client_id' => 'other'], ['state' => null], ['state' => 'short'], ['state' => "0123456789abcdef\nx"],
        ];
        foreach ($bad as $change) {
            $this->open($change)->assertStatus(400)->assertHeaderMissing('Location');
            $this->signIn('doctor@dentlegal.test', self::PASSWORD, $change)->assertStatus(400)->assertHeaderMissing('Location');
        }
        foreach ([['code_challenge' => null], ['code_challenge_method' => 'plain'], ['response_type' => 'token']] as $change) {
            $this->open($change)->assertRedirect(self::BACK.'?error=invalid_request&state=state-0123456789abcdef');
            $this->signIn('doctor@dentlegal.test', self::PASSWORD, $change)->assertRedirect(self::BACK.'?error=invalid_request&state=state-0123456789abcdef');
        }
    }

    public function test_wrong_details_unknown_disabled_and_staff_accounts_look_the_same(): void
    {
        User::factory()->dentist()->disabled()->create(['email' => 'disabled@dentlegal.test', 'password' => self::PASSWORD]);
        User::factory()->clinicStaff()->create(['email' => 'staff@dentlegal.test', 'password' => self::PASSWORD]);
        User::factory()->lawyer()->create(['email' => 'lawyer@dentlegal.test', 'password' => self::PASSWORD]);

        foreach ([['doctor@dentlegal.test', 'wrong'], ['nobody@dentlegal.test', 'wrong'], ['disabled@dentlegal.test', self::PASSWORD], ['staff@dentlegal.test', self::PASSWORD], ['lawyer@dentlegal.test', self::PASSWORD]] as [$login, $password]) {
            $this->signIn($login, $password)->assertStatus(422)->assertHeaderMissing('Location')
                ->assertSee('بيانات الدخول غير صحيحة')->assertSee($login)->assertDontSee($password === 'wrong' ? 'value="wrong"' : self::PASSWORD, false);
        }
        $this->signIn('', '')->assertStatus(422)->assertSee('اكتب رقم الجوال');
    }

    public function test_the_lock_out_is_shared_with_the_apps_sign_in(): void
    {
        config(['dentlegal.security.failed_logins_per_account' => 3]);
        for ($i = 1; $i <= 2; $i++) {
            $this->signIn('doctor@dentlegal.test', 'wrong')->assertStatus(422);
        }
        $this->signIn('doctor@dentlegal.test', 'wrong')->assertStatus(429)->assertSee('مؤقتًا');
        $this->signIn('doctor@dentlegal.test', self::PASSWORD)->assertStatus(429);
        $this->postJson('/api/v1/auth/login', ['login' => 'doctor@dentlegal.test', 'password' => self::PASSWORD, 'device' => ['platform' => 'ios']])
            ->assertStatus(429)->assertJsonPath('error.code', 'account_locked');
    }

    public function test_the_page_is_closed_to_scripts_frames_and_caches(): void
    {
        $page = $this->open(['state' => 'state-0123456789abcdef', 'lang' => 'en'])->assertOk()->assertSee('Sign in and continue')->assertSee('dir="ltr"', false);
        $policy = (string) $page->headers->get('Content-Security-Policy');
        $this->assertStringContainsString("default-src 'none'", $policy);
        $this->assertStringContainsString("frame-ancestors 'none'", $policy);
        $this->assertStringContainsString("form-action 'self' sa.dentlegal.consent:;", $policy);
        $this->assertStringNotContainsString('unsafe', $policy);
        $this->assertStringContainsString('no-store', (string) $page->headers->get('Cache-Control'));
        $this->assertStringContainsString("form-action 'self' https://consent.example.test;", (string) $this->open(['redirect_uri' => 'https://consent.example.test/back'])->headers->get('Content-Security-Policy'));
        $page->assertSee('error=access_denied', false);
    }

    public function test_the_form_needs_its_own_page(): void
    {
        $this->app['env'] = 'production'; // Laravel skips the form's token while it runs tests.
        $this->signIn('doctor@dentlegal.test', self::PASSWORD)->assertStatus(419);
    }
}
