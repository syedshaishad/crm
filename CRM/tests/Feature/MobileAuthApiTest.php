<?php

namespace Tests\Feature;

use App\Http\Middleware\CheckLicense;
use App\Http\Middleware\EnsureInstalled;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Routing\Middleware\ThrottleRequests;
use Tests\TestCase;

/** Credential login for native clients (Flutter app) over the v1 API. */
class MobileAuthApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        // Throttle counters share the array cache across tests in one process;
        // rate limiting is framework plumbing, not what these tests cover.
        $this->withoutMiddleware([CheckLicense::class, EnsureInstalled::class, ThrottleRequests::class]);
    }

    private function user(string $email = 'staff@example.test', array $extra = [], string $role = 'staff'): User
    {
        return User::create(array_merge([
            'name' => 'Mobile User', 'email' => $email,
            'password' => bcrypt('secret-pass'), 'role' => $role, 'is_active' => true,
        ], $extra));
    }

    public function test_server_handshake_identifies_a_crm_server(): void
    {
        $this->getJson('/api/v1/server')->assertOk()
            ->assertJson(['ok' => true, 'product' => 'crm'])
            ->assertJsonStructure(['name', 'version'])
            ->assertJsonMissingPath('demo');
    }

    public function test_server_handshake_advertises_demo_login_when_enabled(): void
    {
        config(['demo.enabled' => true, 'demo.email' => 'demo@demo.local', 'demo.password' => 'Demo1234!']);

        $this->getJson('/api/v1/server')->assertOk()
            ->assertJsonPath('demo.email', 'demo@demo.local')
            ->assertJsonPath('demo.password', 'Demo1234!');
    }

    public function test_login_returns_a_token_that_authenticates_api_calls(): void
    {
        $this->user();
        $res = $this->postJson('/api/v1/login', ['email' => 'staff@example.test', 'password' => 'secret-pass', 'device_name' => 'PHPUnit']);
        $res->assertOk()->assertJsonStructure([
            'token',
            'user' => ['id', 'name', 'email', 'role', 'can'],
            'server' => ['name', 'version'],
        ]);
        $token = $res->json('token');

        $this->withHeader('Authorization', 'Bearer '.$token)->getJson('/api/v1/ping')->assertOk()->assertJson(['ok' => true]);
        $this->withHeader('Authorization', 'Bearer '.$token)->getJson('/api/v1/me')->assertOk()->assertJsonPath('user.email', 'staff@example.test');
    }

    public function test_login_rejects_bad_credentials_and_disabled_accounts(): void
    {
        $this->user();
        $this->postJson('/api/v1/login', ['email' => 'staff@example.test', 'password' => 'wrong'])->assertStatus(401);
        $this->postJson('/api/v1/login', ['email' => 'nobody@example.test', 'password' => 'x'])->assertStatus(401);

        $this->user('off@example.test', ['is_active' => false]);
        $this->postJson('/api/v1/login', ['email' => 'off@example.test', 'password' => 'secret-pass'])->assertStatus(403);
    }

    public function test_login_accepts_a_differently_cased_email(): void
    {
        // Phone keyboards capitalize the first letter; emails are case-insensitive.
        $this->user('staff@example.test');
        $this->postJson('/api/v1/login', ['email' => 'Staff@Example.Test', 'password' => 'secret-pass'])
            ->assertOk()
            ->assertJsonStructure(['token']);
    }

    public function test_two_factor_accounts_need_a_code_and_recovery_codes_are_single_use(): void
    {
        $this->user('2fa@example.test', [
            'twofa_enabled' => true,
            'twofa_secret' => totp_secret(),
            'twofa_recovery_codes' => json_encode([bcrypt('RECOVERY-CODE')]),
        ]);
        $base = ['email' => '2fa@example.test', 'password' => 'secret-pass'];

        $this->postJson('/api/v1/login', $base)->assertStatus(401)->assertJson(['twofa' => true]);
        $this->postJson('/api/v1/login', $base + ['code' => 'WRONG-CODE'])->assertStatus(401);
        $this->postJson('/api/v1/login', $base + ['code' => 'RECOVERY-CODE'])->assertOk()->assertJsonStructure(['token']);
        // Single use: the same recovery code no longer works.
        $this->postJson('/api/v1/login', $base + ['code' => 'RECOVERY-CODE'])->assertStatus(401);
    }

    public function test_logout_revokes_only_the_current_token(): void
    {
        $user = $this->user();
        $first = $user->createToken('device-a', ['*']);
        $second = $user->createToken('device-b', ['*']);

        $this->withHeader('Authorization', 'Bearer '.$first->plainTextToken)->postJson('/api/v1/logout')->assertOk();

        // The signing-out device's token is gone; the other device stays in.
        $this->assertDatabaseMissing('personal_access_tokens', ['id' => $first->accessToken->id]);
        $this->assertDatabaseHas('personal_access_tokens', ['id' => $second->accessToken->id]);
    }
}
