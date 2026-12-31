<?php

namespace Tests\Feature\Auth;

use App\Modules\Identity\Http\Controllers\Dashboard\DashboardAuthController;
use App\Modules\Identity\Models\Invitation;
use App\Modules\Identity\Models\User;
use Tests\TestCase;

/** An email provider that is down must not fail the invitation: the admin still gets the link to send by hand. */
class InviteMailDownTest extends TestCase
{
    public function test_a_lawyer_invitation_succeeds_when_the_mail_server_is_down(): void
    {
        config(['mail.default' => 'smtp', 'mail.mailers.smtp.host' => '127.0.0.1', 'mail.mailers.smtp.port' => 1, 'mail.mailers.smtp.timeout' => 2]);
        $admin = User::factory()->create(['phone_e164' => null, 'email' => 'admin@dentlegal.test', 'password' => 'password-123', 'two_factor_confirmed_at' => now()]);
        $admin->assignRole('super_admin');
        $this->withHeaders(['Origin' => 'http://localhost', 'Referer' => 'http://localhost/'])
            ->actingAs($admin, 'web')->withSession([DashboardAuthController::PASSED => time()]);

        $this->postJson('/api/v1/admin/lawyers', ['name' => 'أ. محامية', 'email' => 'lawyer@dentlegal.test', 'license_no' => '1/1'])
            ->assertCreated()
            ->assertJsonPath('data.email', 'lawyer@dentlegal.test')
            ->assertJsonStructure(['data' => ['invite_url']]);

        $this->assertSame(1, Invitation::query()->where('email', 'lawyer@dentlegal.test')->value('sent_count'));
    }
}
