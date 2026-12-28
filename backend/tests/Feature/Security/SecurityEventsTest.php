<?php

namespace Tests\Feature\Security;

use App\Modules\Audit\AuditLogger;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use App\Modules\Identity\TwoFactor\Totp;
use App\Modules\Security\Models\SecurityEvent;
use App\Modules\Security\SecurityEventType;
use App\Modules\Security\SecurityMonitor;
use App\Modules\Security\Severity;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\Config;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Str;
use Illuminate\Testing\TestResponse;
use Tests\TestCase;

/**
 * Security monitoring (docs/runbook.md «تنبيهات الأمان»): events per type and threshold, the account lock-out and its
 * backoff, append-only storage, the throttled webhook, the daily digest and the admin page's API. Synthetic data only.
 */
class SecurityEventsTest extends TestCase
{
    private const DEVICE = ['platform' => 'android', 'name' => 'Pixel test', 'app_version' => '1.0.0 (1)'];

    private const BROWSER = 'Mozilla/5.0 (Macintosh; Intel Mac OS X 10_15_7) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/131.0.0.0 Safari/537.36';

    protected function setUp(): void
    {
        parent::setUp();
        Http::fake();
        Config::set('dentlegal.ai_health.webhook_url', null);
    }

    private function dentist(string $phone = '+966551230001', string $password = 'Dent-pass-2026'): User
    {
        return User::factory()->dentist()->create(['phone_e164' => $phone, 'password' => $password]);
    }

    private function appLogin(string $login, string $password, string $ip = '10.1.0.1'): TestResponse
    {
        return $this->withServerVariables(['REMOTE_ADDR' => $ip])->postJson('/api/v1/auth/login', ['login' => $login, 'password' => $password, 'device' => self::DEVICE]);
    }

    private function admin(string $email = 'admin@dentlegal.test', Role $role = Role::SuperAdmin): User
    {
        $admin = User::factory()->create(['phone_e164' => null, 'email' => $email, 'password' => 'password-123']);
        $admin->assignRole($role->value);
        $admin->forceFill(['two_factor_secret' => Totp::newSecret(), 'two_factor_confirmed_at' => now()])->save();

        return $admin;
    }

    private function asAdmin(User $admin): void
    {
        $this->app['auth']->forgetGuards();
        $this->flushSession();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/'])
            ->actingAs($admin, 'web')->withSession([DashboardAuthController::PASSED => time()]);
    }

    /** @return list<SecurityEvent> */
    private function events(SecurityEventType $type): array
    {
        return SecurityEvent::query()->where('type', $type->value)->orderBy('id')->get()->all();
    }

    public function test_five_wrong_passwords_lock_the_account_with_a_clear_message_even_for_the_right_password(): void
    {
        $this->dentist();
        for ($i = 1; $i <= 4; $i++) {
            $this->appLogin('0551230001', 'Wrong-pass-'.$i)->assertStatus(422)->assertJsonPath('error.code', 'invalid_credentials');
        }
        $this->assertSame([], $this->events(SecurityEventType::AccountLocked));

        $locked = $this->appLogin('0551230001', 'Wrong-pass-5')->assertStatus(429)->assertJsonPath('error.code', 'account_locked');
        $this->assertStringContainsString('مؤقتًا', (string) $locked->json('error.message'));
        $this->assertStringContainsString('5 دقيقة', (string) $locked->json('error.message'));
        $this->assertSame('300', $locked->headers->get('Retry-After'));

        // Locked: the right password gets the same answer, from any address.
        $this->appLogin('0551230001', 'Dent-pass-2026', '10.9.9.9')->assertStatus(429)->assertJsonPath('error.code', 'account_locked');

        [$event] = $this->events(SecurityEventType::AccountLocked);
        $this->assertSame(Severity::Medium, $event->severity);
        $this->assertEquals(['surface' => 'app', 'failures' => 5, 'level' => 1, 'lock_minutes' => 5, 'known_account' => true], $event->details);
        $this->assertNotNull($event->user_id);
    }

    public function test_the_lock_ends_on_its_own_backs_off_exponentially_and_a_success_resets_it(): void
    {
        $this->dentist();
        $fail = fn () => $this->appLogin('0551230001', 'Wrong-pass-1');

        foreach (range(1, 5) as $_) {
            $fail();
        }
        $this->travel(5)->minutes();
        $this->travel(1)->seconds();
        foreach (range(1, 5) as $_) {
            $fail();
        }
        $second = $this->appLogin('0551230001', 'Dent-pass-2026')->assertStatus(429);
        $this->assertSame('600', $second->headers->get('Retry-After')); // 10 minutes: doubled

        // Past the older per-login limit too (10 failures an hour, PasswordLogin), still within the backoff's 24 hours.
        $this->travel(61)->minutes();
        foreach (range(1, 5) as $_) {
            $fail();
        }
        $levels = array_map(fn (SecurityEvent $e) => [$e->details['level'], $e->details['lock_minutes'], $e->severity], $this->events(SecurityEventType::AccountLocked));
        $this->assertSame([[1, 5, Severity::Medium], [2, 10, Severity::Medium], [3, 20, Severity::High]], $levels);

        // Unlocked after the 20 minutes; the right password signs in and resets the backoff.
        $this->travel(21)->minutes();
        $this->appLogin('0551230001', 'Dent-pass-2026')->assertOk();
        foreach (range(1, 5) as $_) {
            $fail();
        }
        $this->assertSame(1, $this->events(SecurityEventType::AccountLocked)[3]->details['level']);
    }

    public function test_unknown_accounts_lock_like_real_ones(): void
    {
        foreach (range(1, 4) as $_) {
            $this->appLogin('0559999990', 'Wrong-pass-1')->assertStatus(422);
        }
        $this->appLogin('0559999990', 'Wrong-pass-1')->assertStatus(429)->assertJsonPath('error.code', 'account_locked');
        $this->assertFalse($this->events(SecurityEventType::AccountLocked)[0]->details['known_account']);
    }

    public function test_failures_from_one_address_across_accounts_raise_a_high_event_and_a_throttled_webhook(): void
    {
        Config::set('dentlegal.ai_health.webhook_url', 'https://hooks.example.test/alert');
        foreach (range(1, 20) as $i) {
            $this->appLogin('05599900'.str_pad((string) $i, 2, '0', STR_PAD_LEFT), 'Wrong-pass-1', '10.7.7.7');
        }

        $events = $this->events(SecurityEventType::LoginFailuresIp);
        $this->assertCount(1, $events); // once per window, at the threshold (10)
        $this->assertSame(Severity::High, $events[0]->severity);
        $this->assertSame('10.7.7.7', $events[0]->ip);
        $this->assertSame(10, $events[0]->details['failures']);
        Http::assertSentCount(1);
        Http::assertSent(fn ($r) => $r->url() === 'https://hooks.example.test/alert'
            && str_contains($r['text'], 'محاولات دخول خاطئة متكررة') && ! str_contains($r['text'], '10.7.7.7'));

        // A second high event of the same type within the throttle period is held back, and counted in the next message.
        $this->travel(11)->minutes();
        foreach (range(1, 10) as $i) {
            $this->appLogin('05598800'.str_pad((string) $i, 2, '0', STR_PAD_LEFT), 'Wrong-pass-1', '10.7.7.7');
        }
        $this->assertCount(2, $this->events(SecurityEventType::LoginFailuresIp));
        Http::assertSentCount(1);

        $this->travel(16)->minutes();
        foreach (range(1, 10) as $i) {
            $this->appLogin('05597700'.str_pad((string) $i, 2, '0', STR_PAD_LEFT), 'Wrong-pass-1', '10.7.7.7');
        }
        Http::assertSentCount(2);
        Http::assertSent(fn ($r) => str_contains($r['text'], 'و1 أحداث مماثلة'));
    }

    public function test_without_a_webhook_high_events_are_still_recorded(): void
    {
        app(SecurityMonitor::class)->record(SecurityEventType::CodeBruteForce, null, null, ['kind' => 'otp'], false);

        $this->assertCount(1, $this->events(SecurityEventType::CodeBruteForce));
        Http::assertNothingSent();
    }

    public function test_portal_wrong_passwords_lock_the_account_and_wrong_codes_count_too(): void
    {
        $admin = $this->admin();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/']);
        foreach (range(1, 4) as $i) {
            $this->withServerVariables(['REMOTE_ADDR' => "10.2.0.{$i}"])->postJson('/login', ['email' => $admin->email, 'password' => 'nope-'.$i])->assertStatus(422);
        }
        $this->withServerVariables(['REMOTE_ADDR' => '10.2.0.9'])->postJson('/login', ['email' => 'ADMIN@dentlegal.test', 'password' => 'nope'])
            ->assertStatus(429)->assertJsonPath('error.code', 'account_locked');
        $this->postJson('/login', ['email' => $admin->email, 'password' => 'password-123'])->assertStatus(429);
        $this->assertSame('portal', $this->events(SecurityEventType::AccountLocked)[0]->details['surface']);

        // Wrong two-factor codes after the right password: a high event at the threshold, and the lock-out.
        $this->travel(6)->minutes();
        $this->postJson('/login', ['email' => $admin->email, 'password' => 'password-123'])->assertOk();
        foreach (range(1, 4) as $_) {
            $this->postJson('/two-factor-challenge', ['code' => '000000'])->assertStatus(422)->assertJsonPath('error.code', 'invalid_code');
        }
        $this->travel(61)->seconds(); // past the route's per-minute limit
        $this->postJson('/two-factor-challenge', ['code' => '000000'])->assertStatus(429)->assertJsonPath('error.code', 'account_locked');

        [$twoFactor] = $this->events(SecurityEventType::TwoFactorFailures);
        $this->assertSame((string) $admin->id, $twoFactor->user_id);
        $this->assertSame(Severity::High, $twoFactor->severity);
        $this->assertSame(10, $this->events(SecurityEventType::AccountLocked)[1]->details['lock_minutes']);
    }

    public function test_a_portal_sign_in_from_a_new_device_is_recorded_but_not_the_first_one_or_a_browser_update(): void
    {
        $admin = $this->admin();
        $signIn = function (string $ua) use ($admin): void {
            $this->app['auth']->forgetGuards();
            $this->flushSession();
            $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/', 'User-Agent' => $ua]);
            $this->postJson('/login', ['email' => $admin->email, 'password' => 'password-123'])->assertOk();
            $admin->refresh()->forceFill(['two_factor_last_step' => null])->save(); // the same code may be used again here
            $code = Totp::code((string) $admin->two_factor_secret, intdiv(time(), Totp::PERIOD));
            $this->postJson('/two-factor-challenge', ['code' => $code])->assertOk();
        };

        $signIn(self::BROWSER);
        $signIn(str_replace('131.0.0.0', '132.0.6834.83', self::BROWSER)); // the same browser, updated
        $this->assertSame([], $this->events(SecurityEventType::NewDevice));

        $signIn('Mozilla/5.0 (Windows NT 10.0; Win64; x64; rv:133.0) Gecko/20100101 Firefox/133.0');
        [$event] = $this->events(SecurityEventType::NewDevice);
        $this->assertSame(Severity::Medium, $event->severity);
        $this->assertSame('super_admin', $event->details['role']);
        $this->assertSame(16, strlen($event->details['device_hash']));
        $this->assertStringNotContainsString('133', $event->details['device']);
    }

    public function test_activation_code_guessing_is_recorded_per_phone_and_per_address(): void
    {
        foreach (range(1, 5) as $i) {
            $this->withServerVariables(['REMOTE_ADDR' => "10.3.0.{$i}"])
                ->postJson('/api/v1/auth/activate', ['phone' => '0551112222', 'code' => '00000'.$i, 'password' => 'Dent-pass-2026', 'device' => self::DEVICE])
                ->assertStatus(422);
        }
        $events = $this->events(SecurityEventType::CodeBruteForce);
        $this->assertCount(1, $events);
        $this->assertEquals(['kind' => 'activation', 'scope' => 'account', 'failures' => 5, 'window_minutes' => 10], $events[0]->details);

        foreach (range(1, 5) as $i) {
            $this->withServerVariables(['REMOTE_ADDR' => '10.3.9.9'])
                ->postJson('/api/v1/auth/activate', ['phone' => '05511133'.$i.'0', 'code' => '123456', 'password' => 'Dent-pass-2026', 'device' => self::DEVICE]);
        }
        $this->assertSame('ip', $this->events(SecurityEventType::CodeBruteForce)[1]->details['scope']);
        $this->assertSame('10.3.9.9', $this->events(SecurityEventType::CodeBruteForce)[1]->ip);
        // The phone number is never stored in the event.
        $this->assertStringNotContainsString('0551112222', json_encode(SecurityEvent::query()->get()->toArray(), JSON_UNESCAPED_UNICODE) ?: '');
    }

    public function test_many_denied_requests_from_one_user_are_recorded_once_per_window(): void
    {
        Route::middleware(['api', 'auth:sanctum'])->get('/api/v1/_forbidden_probe', fn () => abort(403));
        $dentist = $this->actingAsDentist();
        foreach (range(1, 35) as $_) {
            $this->getJson('/api/v1/_forbidden_probe')->assertForbidden();
        }
        $events = $this->events(SecurityEventType::AccessDeniedBurst);
        $this->assertCount(1, $events);
        $this->assertSame((string) $dentist->id, $events[0]->user_id);
        $this->assertEquals(['denials' => 30, 'last_status' => 403, 'last_code' => 'forbidden', 'window_minutes' => 10], $events[0]->details);
    }

    public function test_routine_denials_like_the_nda_gate_are_not_counted(): void
    {
        Route::middleware(['api'])->get('/api/v1/_nda_probe', fn () => response()->json(['error' => ['code' => 'nda_required', 'message' => 'x']], 403));
        foreach (range(1, 35) as $_) {
            $this->getJson('/api/v1/_nda_probe')->assertForbidden();
        }
        $this->assertSame([], $this->events(SecurityEventType::AccessDeniedBurst));
    }

    public function test_audited_admin_publish_ai_and_recovery_actions_are_surfaced(): void
    {
        $admin = $this->admin();
        $other = $this->admin('admin2@dentlegal.test');
        $this->asAdmin($admin);
        $audit = app(AuditLogger::class);

        $audit->record('nda.published', $admin, $admin, ['version' => 2]);
        $audit->record('ai.spend_limit_updated', $admin);
        $audit->record('invitation.created', $admin, null, ['role' => 'support_admin']);
        $audit->record('invitation.created', $admin, null, ['role' => 'lawyer']); // not an admin change
        $audit->record('user.deactivated', $admin, $other);
        $audit->record('user.deactivated', $admin, $this->dentist()); // a dentist: not an admin change
        $audit->record('admin.role_changed', $admin, $other, ['from' => 'super_admin', 'to' => 'content_admin']);
        $audit->record('two_factor.recovery_code_used', $other, $other, ['remaining' => 7]);
        $audit->record('case.created', $admin); // ignored

        $this->assertCount(1, $this->events(SecurityEventType::ContentPublished));
        $this->assertSame('nda.published', $this->events(SecurityEventType::ContentPublished)[0]->details['action']);
        $this->assertCount(1, $this->events(SecurityEventType::AiSettingsChanged));
        $admins = array_map(fn (SecurityEvent $e) => $e->details['action'], $this->events(SecurityEventType::AdminRoleChanged));
        $this->assertSame(['invitation.created', 'user.deactivated', 'admin.role_changed'], $admins);
        $this->assertSame('content_admin', $this->events(SecurityEventType::AdminRoleChanged)[2]->details['to']);
        $this->assertSame(7, $this->events(SecurityEventType::RecoveryCodeUsed)[0]->details['remaining']);
        $this->assertSame(6, SecurityEvent::query()->count());
    }

    public function test_an_access_code_and_a_password_reset_are_recorded_for_the_dentist(): void
    {
        $admin = $this->admin();
        $dentist = $this->dentist();
        $this->asAdmin($admin);
        $this->postJson("/api/v1/admin/users/{$dentist->id}/access-code")->assertOk();

        [$event] = $this->events(SecurityEventType::PasswordReset);
        $this->assertSame((string) $dentist->id, $event->user_id);
        $this->assertSame((string) $admin->id, $event->details['actor_id']);
        $this->assertSame(Severity::Low, $event->severity);
    }

    public function test_ai_usage_spikes_are_recorded_once_per_user_and_period(): void
    {
        Config::set('dentlegal.security.ai_spike_credits_hour', 100);
        Config::set('dentlegal.security.ai_spike_credits_day', 1000);
        $heavy = $this->dentist();
        $light = $this->dentist('+966551230002');
        $usage = fn (User $u, int $credits, int $minutesAgo) => DB::table('credit_transactions')->insert([
            'id' => (string) Str::uuid7(), 'user_id' => $u->id, 'type' => 'usage', 'balance_after_micros' => 0, 'operation' => 'consult',
            'cost_micros' => $credits * 10_000, 'created_at' => now()->subMinutes($minutesAgo),
        ]);
        $usage($heavy, 150, 10);
        $usage($heavy, 80, 20);
        $usage($light, 60, 5);
        $usage($light, 500, 120); // outside the hour

        $this->artisan('security:scan-ai-usage')->assertSuccessful();
        $this->artisan('security:scan-ai-usage')->assertSuccessful();

        $events = $this->events(SecurityEventType::AiUsageSpike);
        $this->assertCount(1, $events);
        $this->assertSame((string) $heavy->id, $events[0]->user_id);
        $this->assertSame(Severity::High, $events[0]->severity); // 230 credits ≥ twice 100
        $this->assertEquals(['period' => 'hour', 'credits' => 230, 'threshold' => 100, 'requests' => 2], $events[0]->details);
        $this->assertNull($events[0]->ip);
    }

    public function test_security_events_are_append_only(): void
    {
        $event = app(SecurityMonitor::class)->record(SecurityEventType::NewDevice, null, null, [], false);

        foreach (['update security_events set severity = \'low\'', 'delete from security_events', 'truncate security_events'] as $sql) {
            try {
                DB::transaction(fn () => DB::statement($sql));
                $this->fail("{$sql} should be rejected");
            } catch (QueryException $e) {
                $this->assertStringContainsString('append-only', $e->getMessage());
            }
        }
        $this->assertSame(Severity::Medium, $event->fresh()?->severity);
    }

    public function test_retention_removes_events_past_two_years_only(): void
    {
        $monitor = app(SecurityMonitor::class);
        $this->travel(-25)->months();
        $monitor->record(SecurityEventType::PasswordReset, null, null, [], false);
        $this->travelBack();
        $monitor->record(SecurityEventType::PasswordReset, null, null, [], false);

        $this->artisan('retention:purge')->assertSuccessful();

        $this->assertSame(1, SecurityEvent::query()->count());
    }

    /** Mail::raw, like the AI health digest: read from the array mailer (Mail::fake does not record raw mail). */
    public function test_the_daily_digest_goes_to_active_admins_and_extra_recipients_without_addresses(): void
    {
        $this->admin();
        $this->admin('auditor@dentlegal.test', Role::Auditor);
        $this->admin('content@dentlegal.test', Role::ContentAdmin); // no admin.security.view: no digest
        $this->admin('gone@dentlegal.test')->forceFill(['status' => 'disabled'])->save();
        Config::set('dentlegal.security.digest_recipients', ['security@dentlegal.test']);
        Config::set('dentlegal.ai_health.recipients', ['ops@dentlegal.test', 'Admin@dentlegal.test']);
        $monitor = app(SecurityMonitor::class);
        $monitor->record(SecurityEventType::LoginFailuresIp, null, null, ['failures' => 10], '10.5.5.5');
        $monitor->record(SecurityEventType::ContentPublished, null, null, [], '10.5.5.5');
        $this->travel(-2)->days();
        $monitor->record(SecurityEventType::AccountLocked, null, null, [], false);
        $this->travelBack();

        $this->artisan('security:digest')->assertSuccessful();

        $messages = array_values(app('mailer')->getSymfonyTransport()->messages()->all());
        $this->assertCount(1, $messages);
        $mail = $messages[0]->getOriginalMessage();
        $to = array_map(fn ($a) => $a->getAddress(), $mail->getTo());
        $this->assertEqualsCanonicalizing(['admin@dentlegal.test', 'auditor@dentlegal.test', 'security@dentlegal.test', 'ops@dentlegal.test'], $to);
        $this->assertStringContainsString('1 أحداث عالية الخطورة', (string) $mail->getSubject());
        $body = (string) $mail->getTextBody();
        $this->assertStringContainsString('الأحداث: 2 · عالية: 1 · متوسطة: 0 · منخفضة: 1', $body);
        $this->assertStringContainsString('محاولات دخول خاطئة متكررة من عنوان واحد: 1', $body);
        $this->assertStringNotContainsString('إيقاف مؤقت', $body);
        $this->assertStringNotContainsString('10.5.5.5', $body);
    }

    public function test_a_quiet_day_digest_says_so_and_it_is_scheduled(): void
    {
        $this->admin();
        $this->artisan('security:digest')->assertSuccessful();
        $mail = array_values(app('mailer')->getSymfonyTransport()->messages()->all())[0]->getOriginalMessage();
        $this->assertStringContainsString('لا أحداث', (string) $mail->getSubject());

        $this->artisan('schedule:list')->expectsOutputToContain('security:digest')->expectsOutputToContain('security:scan-ai-usage')->assertSuccessful();
    }

    public function test_the_admin_page_lists_filters_and_counts_events(): void
    {
        $admin = $this->admin();
        $dentist = $this->dentist();
        $monitor = app(SecurityMonitor::class);
        $monitor->record(SecurityEventType::AccountLocked, null, (string) $dentist->id, ['level' => 1], '10.6.0.1');
        $monitor->record(SecurityEventType::LoginFailuresIp, null, null, ['failures' => 10], '10.6.0.2');
        $this->travel(-3)->days();
        $monitor->record(SecurityEventType::ContentPublished, null, (string) $admin->id, [], false);
        $this->travel(-10)->days();
        $monitor->record(SecurityEventType::ContentPublished, null, null, [], false);
        $this->travelBack();

        $this->asAdmin($admin);
        $list = $this->getJson('/api/v1/admin/security/events')->assertOk();
        $list->assertJsonPath('meta.total', 4)->assertJsonPath('data.0.type', 'login_failures_ip')->assertJsonPath('data.0.ip', '10.6.0.2');
        $list->assertJsonPath('data.1.user.name', $dentist->name)->assertJsonPath('data.1.user.role', 'dentist')->assertJsonPath('data.1.details.level', 1);

        $this->getJson('/api/v1/admin/security/events?severity=high')->assertOk()->assertJsonPath('meta.total', 1);
        $this->getJson('/api/v1/admin/security/events?type=content_published')->assertOk()->assertJsonPath('meta.total', 2);
        $this->getJson('/api/v1/admin/security/events?from='.now()->subDays(5)->toDateString())->assertOk()->assertJsonPath('meta.total', 3);
        $this->getJson('/api/v1/admin/security/events?type=nope')->assertStatus(422);

        $summary = $this->getJson('/api/v1/admin/security/summary')->assertOk();
        $summary->assertJsonPath('data.last_24h', ['total' => 2, 'high' => 1, 'medium' => 1, 'low' => 0]);
        $summary->assertJsonPath('data.last_7d.total', 3)->assertJsonPath('data.by_type_7d.content_published', 1);
        $this->assertCount(count(SecurityEventType::cases()), $summary->json('data.types'));
    }

    public function test_the_admin_page_needs_the_security_permission_and_two_factor(): void
    {
        $this->getJson('/api/v1/admin/security/events')->assertUnauthorized();

        $lawyer = User::factory()->lawyer()->create(['two_factor_confirmed_at' => now()]);
        $this->asAdmin($lawyer);
        $this->getJson('/api/v1/admin/security/events')->assertForbidden();
        $this->getJson('/api/v1/admin/security/health')->assertForbidden();

        // Admin roles without `admin.security.view` are refused; the auditor (read-only) has it.
        $this->asAdmin($this->admin('content@dentlegal.test', Role::ContentAdmin));
        $this->getJson('/api/v1/admin/security/events')->assertForbidden();
        $this->asAdmin($this->admin('auditor@dentlegal.test', Role::Auditor));
        $this->getJson('/api/v1/admin/security/events')->assertOk();
        $this->getJson('/api/v1/admin/security/summary')->assertOk();

        $admin = $this->admin();
        $this->app['auth']->forgetGuards();
        $this->flushSession();
        $this->actingAs($admin, 'web'); // signed in, but no code checked in this session
        $this->getJson('/api/v1/admin/security/summary')->assertForbidden()->assertJsonPath('error.code', 'two_factor_required');
    }
}
