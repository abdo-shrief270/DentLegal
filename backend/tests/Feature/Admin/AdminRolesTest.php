<?php

namespace Tests\Feature\Admin;

use App\Modules\Admin\Actions\ChangeAdminRole;
use App\Modules\Admin\Actions\SetUserActive;
use App\Modules\Audit\AuditLog;
use App\Modules\Identity\Enums\Role;
use App\Modules\Identity\Enums\UserStatus;
use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\Invitation;
use App\Modules\Identity\Models\User;
use App\Support\Api\ApiException;
use Database\Seeders\RoleSeeder;
use Illuminate\Database\QueryException;
use Illuminate\Routing\Route as RouteDef;
use Illuminate\Support\Facades\Artisan;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Route;
use Illuminate\Support\Str;
use Spatie\Permission\Models\Role as RoleModel;
use Spatie\Permission\PermissionRegistrar;
use Tests\TestCase;

/** Admin roles and permissions (docs/admin-guide-ar.md «المشرفون والصلاحيات»). Synthetic accounts only. */
class AdminRolesTest extends TestCase
{
    /**
     * One representative endpoint per area. An allowed call answers 200 (reads) or 422 (writes sent with an empty
     * body: validation runs only after the permission check); a refused one answers 403.
     *
     * @var array<string, array{0: string, 1: string, 2: list<string>}>
     */
    private const AREAS = [
        'overview' => ['GET', '/api/v1/admin/stats/overview', ['super_admin', 'content_admin', 'support_admin', 'finance_admin', 'auditor']],
        'team' => ['GET', '/api/v1/admin/team', ['super_admin']],
        'team invite' => ['POST', '/api/v1/admin/team/invitations', ['super_admin']],
        'settings' => ['GET', '/api/v1/admin/eval-candidates', ['super_admin']],
        'knowledge' => ['GET', '/api/v1/admin/knowledge/sources', ['super_admin', 'content_admin']],
        'consent library' => ['GET', '/api/v1/admin/dc/templates', ['super_admin', 'content_admin']],
        'consent library write' => ['POST', '/api/v1/admin/dc/specialties', ['super_admin', 'content_admin']],
        'nda' => ['GET', '/api/v1/admin/nda/versions', ['super_admin', 'content_admin']],
        'accounts' => ['GET', '/api/v1/admin/dentists', ['super_admin', 'support_admin', 'finance_admin']],
        'accounts write' => ['POST', '/api/v1/admin/lawyers', ['super_admin', 'support_admin']],
        'clinics' => ['GET', '/api/v1/admin/dc/clinics', ['super_admin', 'support_admin', 'auditor']],
        'feedback' => ['GET', '/api/v1/admin/feedback', ['super_admin', 'support_admin', 'auditor']],
        'credits' => ['GET', '/api/v1/admin/addon-packs', ['super_admin', 'support_admin', 'finance_admin', 'auditor']],
        'credits write' => ['POST', '/api/v1/admin/addon-packs', ['super_admin', 'finance_admin']],
        'ai spend' => ['GET', '/api/v1/admin/ai-costs', ['super_admin', 'finance_admin', 'auditor']],
        'ai spend write' => ['PUT', '/api/v1/admin/ai-spend-limit', ['super_admin', 'finance_admin']],
        'ai log' => ['GET', '/api/v1/admin/ai-runs', ['super_admin', 'auditor']],
        'audit' => ['GET', '/api/v1/admin/dc/audit', ['super_admin', 'auditor']],
    ];

    protected function setUp(): void
    {
        parent::setUp();
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/']);
    }

    private function admin(Role $role, array $attributes = []): User
    {
        $user = User::factory()->create(['phone_e164' => null, 'email' => Str::lower(Str::random(10)).'@dentlegal.test', ...$attributes]);
        $user->assignRole($role->value);

        return $user;
    }

    private function signIn(User $user): void
    {
        $user->refresh();
        $user->forceFill(['two_factor_secret' => 'GEZDGNBVGY3TQOJQGEZDGNBVGY3TQOJQ', 'two_factor_confirmed_at' => now()])->save();
        $this->app['auth']->forgetGuards();
        $this->flushSession();
        $this->actingAs($user, 'web')->withSession([DashboardAuthController::PASSED => time()]);
    }

    public function test_each_role_reaches_only_its_areas(): void
    {
        $lawyer = User::factory()->lawyer()->create();
        foreach ([...Role::adminRoles(), Role::Lawyer] as $role) {
            $this->signIn($role === Role::Lawyer ? $lawyer : $this->admin($role));
            foreach (self::AREAS as $area => [$method, $url, $allowed]) {
                $status = $this->json($method, $url, [])->status();
                $ok = in_array($role->value, $allowed, true);
                $expected = $ok ? ($method === 'GET' ? 200 : 422) : 403;
                $this->assertSame($expected, $status, "{$role->value} → {$area}");
            }
        }
    }

    public function test_every_admin_route_requires_an_area_permission(): void
    {
        $open = ['api/v1/admin/stats/overview']; // «نظرة عامة»: every admin role
        $missing = collect(Route::getRoutes()->getRoutes())
            ->filter(fn (RouteDef $r): bool => str_starts_with($r->uri(), 'api/v1/admin/') && ! in_array($r->uri(), $open, true))
            ->reject(fn (RouteDef $r): bool => collect($r->gatherMiddleware())->contains(
                fn ($m): bool => is_string($m) && str_starts_with($m, 'permission:') && $m !== 'permission:admin.access',
            ))
            ->map(fn (RouteDef $r): string => implode('|', $r->methods()).' '.$r->uri())->values()->all();

        $this->assertSame([], $missing, 'admin routes guarded only by admin.access: add the permission of their area');
    }

    public function test_the_session_lists_the_permissions_the_dashboard_shows_pages_by(): void
    {
        $this->signIn($this->admin(Role::FinanceAdmin));
        $res = $this->getJson('/user')->assertOk()
            ->assertJsonPath('data.role', 'admin')
            ->assertJsonPath('data.admin_role', 'finance_admin')
            ->assertJsonPath('data.admin_role_label', 'مشرف المالية');
        $this->assertSame(
            ['admin.access', 'admin.accounts.view', 'admin.ai_spend.manage', 'admin.ai_spend.view', 'admin.credits.manage', 'admin.credits.view'],
            $res->json('data.permissions'),
        );

        $this->signIn(User::factory()->lawyer()->create());
        $this->getJson('/user')->assertOk()->assertJsonPath('data.role', 'lawyer')->assertJsonPath('data.admin_role', null)->assertJsonPath('data.permissions', []);
    }

    public function test_existing_admins_become_super_admins_and_the_step_is_idempotent(): void
    {
        $migration = require database_path('migrations/2026_12_28_100010_split_admin_role.php');
        // The state before the release: a single `admin` role, an admin holding it and an open admin invitation.
        DB::statement('ALTER TABLE invitations DROP CONSTRAINT IF EXISTS invitations_role_check');
        $legacy = RoleModel::findOrCreate('admin', 'web');
        $old = User::factory()->create(['email' => 'legacy.admin@dentlegal.test']);
        $old->assignRole($legacy);
        $invite = Invitation::query()->create([
            'role' => Role::Lawyer, 'name' => 'مشرف مدعو', 'email' => 'invited.admin@dentlegal.test', 'token_hash' => hash('sha256', 'x'),
            'expires_at' => now()->addDay(), 'meta' => [],
        ]);
        DB::table('invitations')->where('id', $invite->id)->update(['role' => 'admin']);
        app(PermissionRegistrar::class)->forgetCachedPermissions();

        $migration->up();
        $migration->up();
        $this->seed(RoleSeeder::class);

        $old = User::query()->findOrFail($old->id);
        $this->assertSame(['super_admin'], $old->getRoleNames()->all());
        $this->assertTrue($old->checkPermissionTo('admin.team.manage'));
        $this->assertSame('super_admin', DB::table('invitations')->where('id', $invite->id)->value('role'));
        $this->assertFalse(RoleModel::query()->where('name', 'admin')->exists());
        $this->expectException(QueryException::class); // the constraint is back: `admin` is no longer a role
        DB::table('invitations')->where('id', $invite->id)->update(['role' => 'admin']);
    }

    public function test_super_admin_changes_a_role_audited_and_a_downgrade_signs_the_account_out(): void
    {
        $super = $this->admin(Role::SuperAdmin);
        $other = $this->admin(Role::SuperAdmin);
        $other->createToken('x');
        DB::table('sessions')->insert(['id' => Str::random(40), 'user_id' => $other->id, 'payload' => '', 'last_activity' => time()]);
        $this->signIn($super);

        $this->patchJson("/api/v1/admin/team/{$other->id}/role", ['role' => 'auditor'])->assertOk()
            ->assertJsonPath('data.role', 'auditor')->assertJsonPath('data.role_label', 'مدقق (قراءة فقط)');
        $this->assertSame(['auditor'], $other->fresh()?->getRoleNames()->all());
        $this->assertSame(0, $other->tokens()->count());
        $this->assertSame(0, DB::table('sessions')->where('user_id', $other->id)->count());
        $log = AuditLog::query()->where('action', 'admin.role_changed')->sole();
        $this->assertSame([$super->id, 'super_admin', $other->id], [$log->actor_id, $log->actor_role, $log->subject_id]);
        $this->assertEquals(['from' => 'super_admin', 'to' => 'auditor', 'downgrade' => true, 'sessions_revoked' => true], $log->metadata); // jsonb keeps its own key order

        // An upgrade keeps the sessions.
        DB::table('sessions')->insert(['id' => Str::random(40), 'user_id' => $other->id, 'payload' => '', 'last_activity' => time()]);
        $this->patchJson("/api/v1/admin/team/{$other->id}/role", ['role' => 'super_admin'])->assertOk();
        $this->assertSame(1, DB::table('sessions')->where('user_id', $other->id)->count());

        // Not an admin role, not an admin account, not yourself.
        $this->patchJson("/api/v1/admin/team/{$other->id}/role", ['role' => 'lawyer'])->assertUnprocessable();
        $this->patchJson('/api/v1/admin/team/'.User::factory()->lawyer()->create()->id.'/role', ['role' => 'auditor'])->assertNotFound();
        $this->patchJson("/api/v1/admin/team/{$super->id}/role", ['role' => 'auditor'])->assertForbidden()->assertJsonPath('error.code', 'cannot_change_self');
        $this->postJson("/api/v1/admin/team/{$super->id}/disable")->assertForbidden()->assertJsonPath('error.code', 'cannot_change_self');
    }

    public function test_the_last_super_admin_can_never_be_disabled_or_demoted(): void
    {
        $last = $this->admin(Role::SuperAdmin);
        $this->admin(Role::SuperAdmin, ['status' => UserStatus::Disabled]); // a disabled super admin does not count
        $actor = $this->admin(Role::Auditor); // the actions hold the rule whoever calls them

        foreach ([fn () => app(SetUserActive::class)($actor, $last, false), fn () => app(ChangeAdminRole::class)($actor, $last, Role::ContentAdmin)] as $attempt) {
            try {
                $attempt();
                $this->fail('the last super admin was changed');
            } catch (ApiException $e) {
                $this->assertSame('last_super_admin', $e->errorCode);
            }
        }
        $this->assertTrue($last->fresh()?->hasRole('super_admin'));
        $this->assertSame(UserStatus::Active, $last->fresh()?->status);

        // With a second active super admin, the first can be disabled from the portal.
        $second = $this->admin(Role::SuperAdmin);
        $this->signIn($second);
        $this->postJson("/api/v1/admin/team/{$last->id}/disable")->assertOk()->assertJsonPath('data.status', 'disabled');
        $this->postJson("/api/v1/admin/team/{$last->id}/enable")->assertOk()->assertJsonPath('data.status', 'active');
    }

    public function test_admin_accounts_are_managed_from_the_team_page_only(): void
    {
        $content = $this->admin(Role::ContentAdmin);
        $this->signIn($this->admin(Role::SupportAdmin));
        $this->postJson("/api/v1/admin/users/{$content->id}/deactivate")->assertForbidden();
        $this->assertSame(UserStatus::Active, $content->fresh()?->status);
        // Dentists stay theirs.
        $dentist = User::factory()->dentist()->create();
        $this->postJson("/api/v1/admin/users/{$dentist->id}/deactivate")->assertOk();
    }

    public function test_a_super_admin_invites_with_a_role_and_the_link_creates_that_role(): void
    {
        $this->signIn($this->admin(Role::SuperAdmin));
        $res = $this->postJson('/api/v1/admin/team/invitations', ['name' => 'مشرفة المالية', 'email' => 'Finance@dentlegal.test', 'role' => 'finance_admin'])
            ->assertCreated()->assertJsonPath('data.status', 'invited')->assertJsonPath('data.role', 'finance_admin');
        $this->postJson('/api/v1/admin/team/invitations', ['name' => 'x', 'email' => 'x@dentlegal.test', 'role' => 'lawyer'])->assertUnprocessable();
        $this->postJson('/api/v1/admin/team/invitations', ['name' => 'مكرر', 'email' => 'finance@dentlegal.test', 'role' => 'auditor'])->assertStatus(409);
        $this->assertDatabaseHas('audit_logs', ['action' => 'invitation.created']);
        $members = $this->getJson('/api/v1/admin/team')->assertOk()->json('data');
        $this->assertContains('finance_admin', array_column($members['members'], 'role'));
        $this->assertSame(Role::adminValues(), array_column($members['roles'], 'value'));

        preg_match('#/invite/([A-Za-z0-9]{48})#', (string) $res->json('data.invite_url'), $m);
        $this->app['auth']->forgetGuards();
        $this->flushSession();
        $this->getJson("/invitations/{$m[1]}")->assertOk()->assertJsonPath('data.role', 'admin')->assertJsonPath('data.admin_role', 'finance_admin');
        $this->postJson("/invitations/{$m[1]}/accept", ['password' => 'a-long-password-123'])->assertCreated();
        $this->assertSame(['finance_admin'], User::query()->where('email', 'finance@dentlegal.test')->sole()->getRoleNames()->all());
    }

    public function test_the_console_invite_takes_a_role(): void
    {
        $this->assertSame(0, Artisan::call('dentlegal:invite-admin', ['email' => 'content@dentlegal.test', 'name' => 'مشرف المحتوى', '--role' => 'content_admin']));
        $this->assertSame('content_admin', Invitation::query()->where('email', 'content@dentlegal.test')->sole()->role->value);
        $this->artisan('dentlegal:invite-admin', ['email' => 'other@dentlegal.test', 'name' => 'x', '--role' => 'lawyer'])->assertFailed();
        $this->artisan('dentlegal:invite-admin', ['email' => 'other@dentlegal.test', 'name' => 'x'])->assertSuccessful();
        $this->assertSame('super_admin', Invitation::query()->where('email', 'other@dentlegal.test')->sole()->role->value);
    }
}
