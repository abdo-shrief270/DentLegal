<?php

namespace Tests\Feature\Consent;

use App\Modules\Identity\Models\User;
use Illuminate\Routing\Route as RouteDef;
use Illuminate\Support\Facades\Route;
use Tests\TestCase;

/** From moving day on, nothing of Dental Consent is read or written here (the setting CONSENT_MOVED). */
class ConsentMovedTest extends TestCase
{
    use ConsentFixtures;

    public function test_an_app_from_before_is_told_to_update_only_after_the_move(): void
    {
        $this->actAs(User::factory()->dentist()->create());
        $this->getJson('/api/v1/dc/clinics')->assertOk();

        config(['dentlegal.consent_program.moved' => true]);

        $this->getJson('/api/v1/dc/clinics')->assertStatus(426)->assertJsonPath('error.code', 'app_update_required');
        $this->postJson('/api/v1/dc/clinics', ['name_ar' => 'عيادة', 'city' => 'جدة'])->assertStatus(426);
        $this->postJson('/api/v1/dc/staff/activate', [])->assertStatus(426);
        $this->assertDatabaseCount('clinics', 0);
        $this->getJson('/api/v1/me')->assertOk(); // DentLegal itself goes on.
    }

    public function test_no_route_of_consent_is_forgotten(): void
    {
        $forgotten = collect(Route::getRoutes()->getRoutes())
            ->filter(fn (RouteDef $r): bool => preg_match('#^api/v1/(admin/)?dc(/|$)#', $r->uri()) === 1)
            ->reject(fn (RouteDef $r): bool => in_array('dc.here', $r->middleware(), true))
            ->map(fn (RouteDef $r): string => $r->uri())->values()->all();

        $this->assertSame([], $forgotten);
    }
}
