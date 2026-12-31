<?php

namespace Tests\Feature\Nda;

use App\Modules\Compliance\Actions\PurgeAccount;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\User;
use App\Modules\Nda\Models\NdaAcceptance;
use App\Modules\Nda\Models\NdaVersion;
use Illuminate\Database\QueryException;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

/** «اتفاقية عدم الإفصاح»: admin versions and publish, the dentist gate, acceptances. Synthetic text and people only. */
class NdaTest extends TestCase
{
    private User $admin;

    protected function setUp(): void
    {
        parent::setUp();
        $this->admin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test', 'password' => 'password-123']);
        $this->admin->assignRole('super_admin');
    }

    private function asAdmin(): void
    {
        $this->admin->refresh()->forceFill(['two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()])->save();
        $this->app['auth']->forgetGuards();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/'])
            ->actingAs($this->admin, 'web')->withSession([DashboardAuthController::PASSED => time()]);
    }

    private function asDentist(User $dentist): void
    {
        // The app, not the portal: no browser origin, no dashboard session.
        unset($this->defaultHeaders['Origin'], $this->defaultHeaders['Referer']);
        $this->flushSession();
        $this->app['auth']->forgetGuards();
        Sanctum::actingAs($dentist, ['dentist']);
    }

    /** A published version, written and published through the admin API. */
    private function publish(string $body = 'نص تجريبي لاتفاقية عدم الإفصاح يلتزم فيه الطبيب بسرية المعلومات.'): NdaVersion
    {
        $this->asAdmin();
        $id = $this->postJson('/api/v1/admin/nda/versions', ['title' => 'اتفاقية عدم الإفصاح', 'body_ar' => $body])->assertCreated()->json('data.id');
        $this->postJson("/api/v1/admin/nda/versions/{$id}/publish")->assertOk();

        return NdaVersion::query()->findOrFail($id);
    }

    public function test_without_a_published_nda_nothing_changes(): void
    {
        $this->asDentist(User::factory()->dentist()->create());

        $this->getJson('/api/v1/cases')->assertOk();
        $this->getJson('/api/v1/me')->assertOk()->assertJsonPath('data.needs_nda', false);
        $this->getJson('/api/v1/nda')->assertOk()
            ->assertJsonPath('data.required', false)->assertJsonPath('data.current', null)->assertJsonPath('data.acceptance', null);

        // A draft alone does not gate anyone.
        $this->asAdmin();
        $this->postJson('/api/v1/admin/nda/versions', ['title' => 'مسودة', 'body_ar' => str_repeat('نص المسودة ', 5)])->assertCreated();
        $this->asDentist(User::factory()->dentist()->create());
        $this->getJson('/api/v1/cases')->assertOk();
    }

    public function test_the_gate_holds_features_until_the_dentist_accepts(): void
    {
        $dentist = User::factory()->dentist()->create(['name' => 'د. اسم تجريبي']);
        $version = $this->publish();
        $this->asDentist($dentist);

        $this->getJson('/api/v1/cases')->assertForbidden()
            ->assertJsonPath('error.code', 'nda_required')->assertJsonPath('error.details.version', 1);
        $this->getJson('/api/v1/consultations')->assertForbidden()->assertJsonPath('error.code', 'nda_required');
        $this->getJson('/api/v1/me/credits')->assertForbidden()->assertJsonPath('error.code', 'nda_required');
        // Outside the gate: the account, the NDA itself.
        $this->getJson('/api/v1/me')->assertOk()->assertJsonPath('data.needs_nda', true);
        $show = $this->getJson('/api/v1/nda')->assertOk()
            ->assertJsonPath('data.required', true)->assertJsonPath('data.accepted', false)
            ->assertJsonPath('data.current.version', 1)->assertJsonPath('data.current.content_sha256', $version->content_sha256);
        $this->assertSame($version->computeHash(), $show->json('data.current.content_sha256'));

        $this->withHeaders(['User-Agent' => 'DentLegal-test', 'X-App-Version' => '1.2.0 (40)'])
            ->postJson('/api/v1/nda/accept', ['nda_version_id' => $version->id, 'content_sha256' => $version->content_sha256, 'platform' => 'ios'])
            ->assertCreated()->assertJsonPath('data.version', 1);

        $row = NdaAcceptance::query()->sole();
        $this->assertSame($dentist->id, $row->user_id);
        $this->assertSame('د. اسم تجريبي', $row->signer_name);
        $this->assertSame('1.2.0 (40)', $row->app_version);
        $this->assertSame('DentLegal-test', $row->user_agent);
        $this->assertSame('ios', $row->platform);
        $this->assertSame('127.0.0.1', $row->ip);
        $this->assertSame($version->content_sha256, $row->content_sha256);
        $this->assertEqualsWithDelta(now()->getTimestamp(), $row->accepted_at->getTimestamp(), 5);
        $this->assertDatabaseHas('audit_logs', ['action' => 'nda.accepted', 'actor_id' => $dentist->id, 'subject_id' => $version->id]);

        $this->getJson('/api/v1/cases')->assertOk();
        $this->getJson('/api/v1/me')->assertJsonPath('data.needs_nda', false);
        $this->getJson('/api/v1/nda')->assertJsonPath('data.required', false)->assertJsonPath('data.accepted', true)
            ->assertJsonPath('data.acceptance.version', 1);

        // Accepting again is a no-op.
        $this->postJson('/api/v1/nda/accept', ['nda_version_id' => $version->id, 'content_sha256' => $version->content_sha256])->assertOk();
        $this->assertSame(1, NdaAcceptance::query()->count());
    }

    public function test_a_new_version_requires_accepting_again_and_old_hashes_are_refused(): void
    {
        $dentist = User::factory()->dentist()->create();
        $v1 = $this->publish();
        $this->asDentist($dentist);
        $this->postJson('/api/v1/nda/accept', ['nda_version_id' => $v1->id, 'content_sha256' => $v1->content_sha256])->assertCreated();

        $v2 = $this->publish('نص الإصدار الثاني من الاتفاقية مع بند إضافي عن مدة الالتزام.');
        $this->assertSame(2, $v2->version);
        $this->asDentist($dentist);

        $this->getJson('/api/v1/cases')->assertForbidden()->assertJsonPath('error.code', 'nda_required')->assertJsonPath('error.details.version', 2);
        // The latest acceptance (of v1) is still shown, but not as accepting the current version.
        $this->getJson('/api/v1/nda')->assertJsonPath('data.required', true)->assertJsonPath('data.acceptance.version', 1);

        // The old version, or the current id with another hash: 409.
        $this->postJson('/api/v1/nda/accept', ['nda_version_id' => $v1->id, 'content_sha256' => $v1->content_sha256])
            ->assertStatus(409)->assertJsonPath('error.code', 'nda_outdated')->assertJsonPath('error.details.current_version', 2);
        $this->postJson('/api/v1/nda/accept', ['nda_version_id' => $v2->id, 'content_sha256' => $v1->content_sha256])
            ->assertStatus(409)->assertJsonPath('error.code', 'nda_outdated');

        $this->postJson('/api/v1/nda/accept', ['nda_version_id' => $v2->id, 'content_sha256' => $v2->content_sha256])->assertCreated();
        $this->getJson('/api/v1/cases')->assertOk();
        $this->assertSame(2, NdaAcceptance::query()->where('user_id', $dentist->id)->count());
    }

    public function test_acceptances_are_append_only(): void
    {
        $dentist = User::factory()->dentist()->create();
        $version = $this->publish();
        $this->asDentist($dentist);
        $this->postJson('/api/v1/nda/accept', ['nda_version_id' => $version->id, 'content_sha256' => $version->content_sha256])->assertCreated();

        foreach ([
            fn () => DB::table('nda_acceptances')->update(['ip' => '10.0.0.1']),
            fn () => DB::table('nda_acceptances')->delete(),
            fn () => DB::statement('TRUNCATE nda_acceptances'),
        ] as $change) {
            try {
                DB::transaction($change);
                $this->fail('The change should have been refused.');
            } catch (QueryException $e) {
                $this->assertStringContainsString('append-only', $e->getMessage());
            }
        }

        // A published version is frozen too.
        try {
            DB::transaction(fn () => DB::table('nda_versions')->update(['body_ar' => 'نص آخر']));
            $this->fail('The change should have been refused.');
        } catch (QueryException $e) {
            $this->assertStringContainsString('cannot change', $e->getMessage());
        }
        $this->assertSame(1, NdaAcceptance::query()->count());
    }

    public function test_the_account_purge_removes_the_acceptances(): void
    {
        $dentist = User::factory()->dentist()->create();
        $version = $this->publish();
        $this->asDentist($dentist);
        $this->postJson('/api/v1/nda/accept', ['nda_version_id' => $version->id, 'content_sha256' => $version->content_sha256])->assertCreated();

        $this->deleteJson('/api/v1/me')->assertNoContent();
        $this->assertSame(1, NdaAcceptance::query()->count()); // kept through the grace period
        app(PurgeAccount::class)($dentist->refresh());

        $this->assertSame(0, NdaAcceptance::query()->count());

        // A hard delete (the load-test clean-up) takes them through the cascade.
        $other = User::factory()->dentist()->create();
        $this->asDentist($other);
        $this->postJson('/api/v1/nda/accept', ['nda_version_id' => $version->id, 'content_sha256' => $version->content_sha256])->assertCreated();
        $other->forceDelete();
        $this->assertSame(0, NdaAcceptance::query()->count());
    }

    public function test_admin_drafts_publish_and_acceptances(): void
    {
        $this->asAdmin();
        $this->getJson('/api/v1/admin/nda/versions')->assertOk()->assertJsonPath('data', []);

        $this->postJson('/api/v1/admin/nda/versions', ['title' => 'ا', 'body_ar' => 'قصير'])->assertUnprocessable();
        $id = $this->postJson('/api/v1/admin/nda/versions', ['title' => 'اتفاقية عدم الإفصاح', 'body_ar' => str_repeat('نص تجريبي ', 5), 'body_en' => ' '])
            ->assertCreated()->assertJsonPath('data.version', 1)->assertJsonPath('data.body_en', null)->assertJsonPath('data.published_at', null)->json('data.id');
        // One draft at a time.
        $this->postJson('/api/v1/admin/nda/versions', ['title' => 'مسودة ثانية', 'body_ar' => str_repeat('نص تجريبي ', 5)])
            ->assertStatus(409)->assertJsonPath('error.code', 'nda_draft_exists');

        $this->patchJson("/api/v1/admin/nda/versions/{$id}", ['body_ar' => str_repeat('نص معدّل ', 5), 'body_en' => 'Synthetic English text.'])
            ->assertOk()->assertJsonPath('data.body_en', 'Synthetic English text.');
        $this->getJson('/api/v1/admin/nda/versions')->assertJsonPath('data.0.status', 'draft');

        $this->postJson("/api/v1/admin/nda/versions/{$id}/publish")->assertOk()->assertJsonPath('data.version', 1);
        $version = NdaVersion::query()->findOrFail($id);
        $this->assertNotNull($version->content_sha256);
        $this->assertDatabaseHas('audit_logs', ['action' => 'nda.published', 'actor_id' => $this->admin->id, 'subject_id' => $id]);
        $this->assertDatabaseHas('audit_logs', ['action' => 'nda.draft_created', 'subject_id' => $id]);

        // A published version cannot be edited, deleted or published again.
        $this->patchJson("/api/v1/admin/nda/versions/{$id}", ['title' => 'عنوان آخر'])->assertStatus(409)->assertJsonPath('error.code', 'invalid_state');
        $this->deleteJson("/api/v1/admin/nda/versions/{$id}")->assertStatus(409);
        $this->postJson("/api/v1/admin/nda/versions/{$id}/publish")->assertStatus(409);

        // A second draft can be discarded.
        $draft = $this->postJson('/api/v1/admin/nda/versions', ['title' => 'مسودة', 'body_ar' => str_repeat('نص تجريبي ', 5)])->assertCreated()->json('data');
        $this->assertSame(2, $draft['version']);
        $this->deleteJson("/api/v1/admin/nda/versions/{$draft['id']}")->assertNoContent();

        $dentist = User::factory()->dentist()->create(['name' => 'د. سلمى التجريبية']);
        User::factory()->dentist()->create();
        $this->asDentist($dentist);
        $this->postJson('/api/v1/nda/accept', ['nda_version_id' => $id, 'content_sha256' => $version->content_sha256])->assertCreated();

        $this->asAdmin();
        $this->getJson('/api/v1/admin/nda/versions')->assertOk()
            ->assertJsonPath('data.0.status', 'current')->assertJsonPath('data.0.acceptances_count', 1)
            ->assertJsonPath('data.0.published_by_name', $this->admin->name)->assertJsonPath('meta.dentists_count', 2);
        $this->getJson("/api/v1/admin/nda/acceptances?nda_version_id={$id}")->assertOk()
            ->assertJsonCount(1, 'data')->assertJsonPath('data.0.dentist_name', 'د. سلمى التجريبية')->assertJsonPath('data.0.version', 1)
            ->assertJsonPath('data.0.ip', '127.0.0.1')->assertJsonPath('data.0.app_version', '1.0.0 (1)');
        $this->getJson('/api/v1/admin/nda/acceptances?q=سلمى')->assertJsonCount(1, 'data');
        $this->getJson('/api/v1/admin/nda/acceptances?q=غير-موجود')->assertJsonCount(0, 'data');

        $csv = $this->get('/api/v1/admin/nda/acceptances?format=csv')->assertOk()->streamedContent();
        $this->assertStringStartsWith("\xEF\xBB\xBFaccepted_at,dentist_name,signer_name,version,ip,app_version", $csv);
        $this->assertStringContainsString('د. سلمى التجريبية', $csv);
    }

    public function test_only_admins_manage_the_nda(): void
    {
        $this->getJson('/api/v1/admin/nda/versions')->assertUnauthorized();

        $this->asDentist(User::factory()->dentist()->create());
        $this->getJson('/api/v1/admin/nda/versions')->assertForbidden();

        $lawyer = User::factory()->lawyer()->create();
        $lawyer->forceFill(['two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()])->save();
        $this->app['auth']->forgetGuards();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/'])
            ->actingAs($lawyer, 'web')->withSession([DashboardAuthController::PASSED => time()]);
        $this->getJson('/api/v1/admin/nda/versions')->assertForbidden();
        $this->postJson('/api/v1/admin/nda/versions', ['title' => 'اتفاقية', 'body_ar' => str_repeat('نص تجريبي ', 5)])->assertForbidden();
        $this->assertSame(0, NdaVersion::query()->count());
    }
}
