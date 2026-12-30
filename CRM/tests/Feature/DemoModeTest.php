<?php

namespace Tests\Feature;

use App\Http\Middleware\CheckLicense;
use App\Http\Middleware\EnsureInstalled;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Routing\Middleware\ThrottleRequests;
use Modules\Clients\Client;
use Tests\TestCase;

class DemoModeTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withoutMiddleware([CheckLicense::class, EnsureInstalled::class, ThrottleRequests::class]);
    }

    public function test_reset_refuses_to_run_when_demo_mode_is_off(): void
    {
        config(['demo.enabled' => false]);
        Client::create(['name' => 'Keep Me']);

        $this->artisan('demo:reset')->assertExitCode(1);

        $this->assertTrue(Client::where('name', 'Keep Me')->exists());
    }

    public function test_reset_wipes_business_data_and_seeds_the_demo(): void
    {
        config(['demo.enabled' => true]);
        Client::create(['name' => 'Visitor Junk', 'email' => 'junk@example.test']);
        User::create([
            'name' => 'Random', 'email' => 'random@example.test',
            'password' => bcrypt('x'), 'role' => 'staff', 'is_active' => true,
        ]);

        $this->artisan('demo:reset')->assertExitCode(0);

        $this->assertFalse(Client::where('email', 'junk@example.test')->exists());
        $this->assertNotEmpty(Client::where('email', 'priya@brightleaf.example')->first());
        $this->assertNotNull(User::where('email', config('demo.email'))->first());
        $this->assertNull(User::where('email', 'random@example.test')->first());
    }

    public function test_demo_login_lands_on_the_dashboard(): void
    {
        config(['demo.enabled' => true]);
        $this->artisan('demo:reset')->assertExitCode(0);

        $this->post('/demo/login')->assertRedirect('/');

        $this->assertAuthenticated();
        $this->assertSame(config('demo.email'), auth()->user()->email);
    }

    public function test_demo_user_cannot_purge_trash(): void
    {
        config(['demo.enabled' => true]);
        $this->artisan('demo:reset')->assertExitCode(0);
        $demo = User::where('email', config('demo.email'))->firstOrFail();

        $this->actingAs($demo)->delete('/trash/clients/1')->assertForbidden();
    }

    public function test_demo_client_can_use_the_portal_but_not_change_its_password(): void
    {
        config(['demo.enabled' => true]);
        $this->artisan('demo:reset')->assertExitCode(0);
        $clientUser = \App\Models\ClientUser::where('email', config('demo.client_email'))->firstOrFail();
        $this->assertNotNull($clientUser->client);

        $this->withSession(['url.intended' => '/'])
            ->post('/portal/login', [
                'email' => config('demo.client_email'),
                'password' => config('demo.client_password'),
            ])->assertRedirect(route('portal.dashboard'));
        $this->assertAuthenticatedAs($clientUser, 'client');

        $this->actingAs($clientUser, 'client')
            ->post('/portal/password', ['current_password' => config('demo.client_password'), 'password' => 'NewPass123!', 'password_confirmation' => 'NewPass123!'])
            ->assertForbidden();
    }

    public function test_demo_user_can_view_but_not_change_settings(): void
    {
        config(['demo.enabled' => true]);
        $this->artisan('demo:reset')->assertExitCode(0);
        $demo = User::where('email', config('demo.email'))->firstOrFail();
        $this->assertSame('admin', $demo->role);

        // Settings pages render read-only for the demo account...
        $this->actingAs($demo)->get('/settings/general')->assertOk();
        $this->actingAs($demo)->get('/settings/license')->assertOk();
        // ...but nothing there can be changed.
        $this->actingAs($demo)->post('/settings/license/activate', ['license_key' => 'XXXX-XXXX-XXXX-XXXX-XXXX'])->assertForbidden();
        $this->actingAs($demo)->put('/settings/account', ['name' => 'Hacked'])->assertForbidden();
    }
}
