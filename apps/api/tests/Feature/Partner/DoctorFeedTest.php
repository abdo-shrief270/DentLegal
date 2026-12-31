<?php

namespace Tests\Feature\Partner;

use App\Modules\Admin\Actions\SetUserActive;
use App\Modules\Compliance\Actions\PurgeAccount;
use App\Modules\Identity\Actions\DeleteAccount;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Models\User;
use App\Modules\Partner\Console\SendDoctorFeed;
use Illuminate\Http\Client\Request;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Http;
use Illuminate\Support\Facades\Log;
use Tests\TestCase;

/** What Dental Consent's own program is told about a doctor (infrastructure: docs/plans/consent-contract.md §2 and §3). */
class DoctorFeedTest extends TestCase
{
    private const URL = 'https://consent.example.test/events';

    private const KEY = '0123456789abcdef0123456789abcdef';

    private function switchOn(): void
    {
        config(['dentlegal.consent_program' => ['events_url' => self::URL, 'events_key' => self::KEY, 'client_secret' => self::KEY]]);
    }

    private function version(User $user): ?int
    {
        return DB::table('doctor_feed')->where('user_id', $user->id)->value('version');
    }

    public function test_every_change_of_a_fact_counts_and_nothing_else_does(): void
    {
        $doctor = User::factory()->dentist()->create();
        $last = $this->version($doctor);
        $this->assertNotNull($last);

        $steps = [
            'name' => fn () => $doctor->update(['name' => 'د. اسم آخر']),
            'phone' => fn () => $doctor->update(['phone_e164' => '+966500000001']),
            'email' => fn () => $doctor->update(['email' => 'other@dentlegal.test']),
            'licence' => fn () => $doctor->dentistProfile()->update(['scfhs_license_no' => '00-TEST-9']),
            'a raw update' => fn () => DB::table('users')->where('id', $doctor->id)->update(['name' => 'x']),
            'role taken' => fn () => $doctor->removeRole(Role::Dentist->value),
            'role given' => fn () => $doctor->assignRole(Role::Dentist->value),
        ];
        foreach ($steps as $what => $step) {
            $step();
            $now = $this->version($doctor);
            $this->assertGreaterThan($last, $now, "$what was not counted");
            $last = $now;
        }

        $doctor->forceFill(['last_login_at' => now(), 'password' => 'Another-pass-1'])->save();
        $doctor->dentistProfile()->update(['city' => 'الرياض']);
        $this->assertSame($last, $this->version($doctor));
    }

    public function test_a_change_that_is_rolled_back_is_not_counted(): void
    {
        $doctor = User::factory()->dentist()->create();
        $before = $this->version($doctor);
        DB::beginTransaction();
        $doctor->update(['name' => 'never']);
        DB::rollBack();

        $this->assertSame($before, $this->version($doctor));
    }

    public function test_an_account_can_still_be_taken_out_of_the_database(): void
    {
        $doctor = User::factory()->dentist()->create();
        DB::table('users')->where('id', $doctor->id)->delete();

        $this->assertNull($this->version($doctor));
    }

    public function test_only_doctors_are_in_the_feed(): void
    {
        $lawyer = User::factory()->lawyer()->create();
        $staff = User::factory()->clinicStaff()->create();
        $lawyer->update(['name' => 'changed']);
        $staff->update(['name' => 'changed']);

        $this->assertNull($this->version($lawyer));
        $this->assertNull($this->version($staff));
    }

    public function test_nothing_is_sent_while_it_is_off(): void
    {
        Http::fake();
        User::factory()->dentist()->create();
        $this->artisan('partner:send-doctors')->assertSuccessful();
        Http::assertNothingSent();
        $this->getJson('/api/v1/partner/doctors')->assertNotFound();
    }

    public function test_a_doctor_is_sent_once_signed_and_with_these_facts_only(): void
    {
        $this->switchOn();
        Http::fake([self::URL => Http::response(status: 204)]);
        $doctor = User::factory()->dentist()->create(['email' => 'doctor@dentlegal.test']);
        $version = $this->version($doctor);

        $this->artisan('partner:send-doctors')->assertSuccessful();
        $this->artisan('partner:send-doctors')->assertSuccessful();

        Http::assertSentCount(1);
        Http::assertSent(function (Request $request) use ($doctor, $version): bool {
            $this->assertSame(['type' => 'doctor.changed', 'doctor' => [
                'id' => $doctor->id, 'version' => $version, 'active' => true, 'name' => $doctor->name,
                'licence_no' => $doctor->dentistProfile?->scfhs_license_no, 'phone' => $doctor->phone_e164, 'email' => 'doctor@dentlegal.test',
            ]], json_decode($request->body(), true));
            $time = $request->header('X-DentLegal-Time')[0];
            $this->assertSame('v1='.hash_hmac('sha256', $time.'.'.$request->body(), self::KEY), $request->header('X-DentLegal-Signature')[0]);
            $this->assertSame("$doctor->id:$version", $request->header('X-DentLegal-Event')[0]);

            return true;
        });
    }

    public function test_a_doctor_who_is_switched_off_deleted_or_purged_is_told_as_not_active(): void
    {
        $this->switchOn();
        Http::fake([self::URL => Http::response(status: 204)]);
        $admin = User::factory()->create();
        $doctor = User::factory()->dentist()->create();
        $told = function (): array {
            $this->artisan('partner:send-doctors');

            return json_decode(Http::recorded()->last()[0]->body(), true)['doctor'];
        };
        $this->assertTrue($told()['active']);

        app(SetUserActive::class)($admin, $doctor, false);
        $this->assertFalse($told()['active']);
        app(SetUserActive::class)($admin, $doctor->refresh(), true);
        $this->assertTrue($told()['active']);

        app(DeleteAccount::class)($doctor->refresh());
        $this->assertFalse($told()['active']);
        app(PurgeAccount::class)(User::withTrashed()->findOrFail($doctor->id));
        $last = $told();
        $this->assertSame([false, null, null, null, null], [$last['active'], $last['name'], $last['licence_no'], $last['phone'], $last['email']]);
    }

    public function test_a_failure_waits_longer_each_time_and_says_once_that_it_is_stuck(): void
    {
        $this->switchOn();
        Http::fake([self::URL => Http::response(status: 503)]);
        Log::spy();
        $doctor = User::factory()->dentist()->create();

        foreach ([60, 300, 1800, 7200, 7200, 7200, 7200] as $i => $wait) {
            $this->artisan('partner:send-doctors');
            $this->artisan('partner:send-doctors'); // too early: not tried
            Http::assertSentCount($i + 1);
            $this->travel($wait + 1)->seconds();
        }
        Log::shouldHaveReceived('error')->once()->with('partner.doctor_feed.stuck', ['doctor_id' => $doctor->id, 'version' => $this->version($doctor), 'answer' => 503, 'attempts' => SendDoctorFeed::ALARM_AT]);

        // A new change does not wait for the old one's turn.
        $this->artisan('partner:send-doctors');
        $doctor->update(['name' => 'new']);
        $this->artisan('partner:send-doctors');
        Http::assertSentCount(9);
    }

    public function test_when_the_other_side_is_down_the_rest_waits_but_one_refusal_holds_up_nobody(): void
    {
        $this->switchOn();
        User::factory()->dentist()->count(3)->create();
        Http::fake([self::URL => Http::sequence()->push(status: 500)->push(status: 422)->push(status: 204)->push(status: 204)]);

        $this->artisan('partner:send-doctors');
        Http::assertSentCount(1);
        $this->artisan('partner:send-doctors'); // the first one waits; the second is refused, the third arrives
        Http::assertSentCount(3);
        $this->assertSame(2, DB::table('doctor_feed')->whereColumn('version', '>', 'sent_version')->count());
    }

    public function test_a_change_during_the_sending_is_sent_too(): void
    {
        $this->switchOn();
        $doctor = User::factory()->dentist()->create();
        $first = true;
        Http::fake(function () use ($doctor, &$first) {
            if ($first) {
                $first = false;
                DB::table('users')->where('id', $doctor->id)->update(['name' => 'meanwhile']);
            }

            return Http::response(status: 204);
        });
        $this->artisan('partner:send-doctors');
        $this->artisan('partner:send-doctors');

        Http::assertSentCount(2);
        $this->assertStringContainsString('meanwhile', Http::recorded()->last()[0]->body());
    }

    public function test_the_list_is_for_the_client_only(): void
    {
        $this->switchOn();
        $doctors = User::factory()->dentist()->count(2)->create()->sortBy('id')->values();
        User::factory()->lawyer()->create();

        $this->getJson('/api/v1/partner/doctors')->assertUnauthorized();
        $this->withBasicAuth('consent', 'wrong')->getJson('/api/v1/partner/doctors')->assertUnauthorized();
        $this->withBasicAuth('other', self::KEY)->getJson('/api/v1/partner/doctors')->assertUnauthorized();
        $this->withBasicAuth('consent', self::KEY)->getJson('/api/v1/partner/doctors')->assertOk()
            ->assertJsonPath('data.*.id', $doctors->pluck('id')->all())->assertJsonPath('next', null)->assertJsonPath('data.0.active', true);
        $this->withBasicAuth('consent', self::KEY)->getJson('/api/v1/partner/doctors?after='.$doctors[0]->id)->assertOk()
            ->assertJsonPath('data.*.id', [$doctors[1]->id]);
        $this->withBasicAuth('consent', self::KEY)->getJson('/api/v1/partner/doctors?after=x')->assertUnprocessable();
    }

    public function test_a_weak_key_sends_nothing(): void
    {
        $this->switchOn();
        config(['dentlegal.consent_program.events_key' => 'short']);
        Http::fake();
        User::factory()->dentist()->create();
        $this->artisan('partner:send-doctors')->assertFailed();
        Http::assertNothingSent();
    }
}
