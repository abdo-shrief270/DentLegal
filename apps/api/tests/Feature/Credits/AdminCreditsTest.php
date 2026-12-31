<?php

namespace Tests\Feature\Credits;

use App\Modules\Credits\Support\CreditLedger;
use App\Modules\Credits\Support\Credits;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use Tests\TestCase;

/** Admins manage dentists' profiles, one-time allowances, add-on packs and grants. Synthetic dentists only. */
class AdminCreditsTest extends TestCase
{
    private User $admin;

    private User $dentist;

    protected function setUp(): void
    {
        parent::setUp();
        config(['dentlegal.credits.default_allowance' => 1000]);
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/']);
        $this->admin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test', 'password' => 'password-123',
            'two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()]);
        $this->admin->assignRole('super_admin');
        $this->dentist = User::factory()->dentist()->create(['name' => 'د. تجربة', 'phone_e164' => '+966550000001']);
        $this->actingAs($this->admin->refresh(), 'web')->withSession([DashboardAuthController::PASSED => time()]);
    }

    public function test_dentist_detail_shows_profile_credits_and_usage(): void
    {
        $ledger = app(CreditLedger::class);
        $hold = $ledger->hold($this->dentist, 'consult', $this->dentist, Credits::toMicros(75));
        $ledger->usage($hold, $this->dentist->id, 52_000, 'consult', 'succeeded', true);
        $ledger->release($hold);

        $this->getJson("/api/v1/admin/dentists/{$this->dentist->id}")->assertOk()
            ->assertJsonPath('data.name', 'د. تجربة')
            ->assertJsonPath('data.phone', '+966550000001')
            ->assertJsonPath('data.credits.allowance', 1000)
            ->assertJsonPath('data.credits.used', 5.2)
            ->assertJsonPath('data.credits.available', 994.8)
            ->assertJsonPath('data.usage.requests', 1);
        $this->getJson('/api/v1/admin/dentists')->assertOk()->assertJsonPath('data.0.credits.available', 994.8);
    }

    public function test_admin_edits_the_profile(): void
    {
        $this->patchJson("/api/v1/admin/dentists/{$this->dentist->id}", [
            'name' => 'د. تجربة معدّلة', 'phone' => '0550000002', 'city' => 'الدمام', 'facility_name' => 'عيادة تجريبية', 'scfhs_license_no' => 'TEST-1',
        ])->assertOk()->assertJsonPath('data.name', 'د. تجربة معدّلة')->assertJsonPath('data.phone', '+966550000002')->assertJsonPath('data.city', 'الدمام');

        $other = User::factory()->dentist()->create(['phone_e164' => '+966550000003']);
        $this->patchJson("/api/v1/admin/dentists/{$this->dentist->id}", ['phone' => '0550000003'])->assertStatus(422);
        $this->assertDatabaseHas('audit_logs', ['action' => 'admin.dentist_updated']);
        $this->assertNotNull($other);
    }

    public function test_allowance_changes_and_addon_grants_are_in_the_history(): void
    {
        $this->putJson("/api/v1/admin/dentists/{$this->dentist->id}/credits/allowance", ['credits' => 300, 'note' => 'تعديل'])
            ->assertOk()->assertJsonPath('data.credits.allowance', 300)->assertJsonPath('data.transaction.amount', -700);

        $pack = $this->postJson('/api/v1/admin/addon-packs', ['name' => 'باقة 500', 'credits' => 500, 'price_sar' => 99])->assertCreated()->json('data');
        $this->postJson("/api/v1/admin/dentists/{$this->dentist->id}/credits/addons", ['pack_id' => $pack['id'], 'note' => 'حوالة بنكية'])
            ->assertCreated()->assertJsonPath('data.credits.addons', 500)->assertJsonPath('data.credits.available', 800)
            ->assertJsonPath('data.transaction.price_sar', 99)->assertJsonPath('data.transaction.pack_name', 'باقة 500');
        $this->postJson("/api/v1/admin/dentists/{$this->dentist->id}/credits/addons", ['credits' => 25])
            ->assertCreated()->assertJsonPath('data.credits.addons', 525);

        $history = $this->getJson("/api/v1/admin/dentists/{$this->dentist->id}/credits/history")->assertOk()->json('data');
        $this->assertSame(['addon', 'addon', 'allowance', 'allowance'], array_column($history, 'type'));
        $this->assertSame($this->admin->name, $history[1]['actor']);
        $this->getJson('/api/v1/admin/addon-packs')->assertOk()->assertJsonPath('data.0.times_granted', 1);
    }

    public function test_packs_are_deactivated_not_deleted_and_inactive_packs_cannot_be_granted(): void
    {
        $pack = $this->postJson('/api/v1/admin/addon-packs', ['name' => 'باقة صغيرة', 'credits' => 100])->assertCreated()->json('data');
        $this->patchJson("/api/v1/admin/addon-packs/{$pack['id']}", ['active' => false, 'price_sar' => 25])->assertOk()
            ->assertJsonPath('data.active', false)->assertJsonPath('data.price_sar', 25);
        $this->postJson("/api/v1/admin/dentists/{$this->dentist->id}/credits/addons", ['pack_id' => $pack['id']])->assertNotFound();
        $this->postJson('/api/v1/admin/addon-packs', ['name' => 'x', 'credits' => 0])->assertStatus(422);
    }

    public function test_dentists_cannot_reach_the_admin_endpoints(): void
    {
        $this->actingAsDentist($this->dentist);
        $this->app['auth']->forgetGuards();
        $this->getJson("/api/v1/admin/dentists/{$this->dentist->id}")->assertUnauthorized();
    }
}
