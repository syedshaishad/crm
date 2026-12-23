<?php

namespace Tests\Feature;

use App\Http\Middleware\CheckLicense;
use App\Http\Middleware\EnsureInstalled;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Routing\Middleware\ThrottleRequests;
use Modules\Clients\Client;
use Modules\Proposals\Proposal;
use Tests\TestCase;

class ProposalSignLinkTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withoutMiddleware([CheckLicense::class, EnsureInstalled::class, ThrottleRequests::class]);
    }

    private function user(string $email, string $role = 'staff'): User
    {
        return User::create([
            'name' => $email, 'email' => $email, 'password' => bcrypt('x'), 'role' => $role, 'is_active' => true,
        ]);
    }

    private function proposal(User $owner, string $status = 'sent', ?string $token = 'tok-abc'): Proposal
    {
        $client = Client::create(['name' => 'Acme']);
        $p = Proposal::create([
            'number' => 'PROP-SL-1', 'client_id' => $client->id, 'status' => $status,
            'issue_date' => now()->toDateString(), 'valid_until' => now()->addDays(7)->toDateString(),
            'gst_rate' => 18, 'sign_token' => $token, 'created_by' => $owner->id, 'assigned_to' => $owner->id,
        ]);
        $p->items()->create(['description' => 'Work', 'qty' => 1, 'rate' => 100, 'amount' => 100, 'tax_rate' => 18]);

        return $p->fresh();
    }

    public function test_owner_can_fetch_the_signing_link_for_a_sent_proposal(): void
    {
        $owner = $this->user('owner@example.test');
        $p = $this->proposal($owner);
        $token = $owner->createToken('test', ['*'])->plainTextToken;

        $this->withHeader('Authorization', 'Bearer '.$token)
            ->getJson("/api/v1/proposals/{$p->id}/sign-link")
            ->assertOk()
            ->assertJsonPath('sign_token', 'tok-abc')
            ->assertJsonPath('url', url('/proposals/sign/tok-abc'));
    }

    public function test_draft_proposals_have_no_link_yet(): void
    {
        $owner = $this->user('owner@example.test');
        $p = $this->proposal($owner, 'draft');
        $token = $owner->createToken('test', ['*'])->plainTextToken;

        $this->withHeader('Authorization', 'Bearer '.$token)
            ->getJson("/api/v1/proposals/{$p->id}/sign-link")
            ->assertStatus(409);
    }

    public function test_another_staff_member_cannot_fetch_it(): void
    {
        $owner = $this->user('owner@example.test');
        $other = $this->user('other@example.test');
        $p = $this->proposal($owner);
        $token = $other->createToken('test', ['*'])->plainTextToken;

        $this->withHeader('Authorization', 'Bearer '.$token)
            ->getJson("/api/v1/proposals/{$p->id}/sign-link")
            ->assertStatus(403);
    }

    public function test_a_missing_token_is_generated_once(): void
    {
        $owner = $this->user('owner@example.test');
        $p = $this->proposal($owner, 'sent', null);
        $token = $owner->createToken('test', ['*'])->plainTextToken;

        $r1 = $this->withHeader('Authorization', 'Bearer '.$token)->getJson("/api/v1/proposals/{$p->id}/sign-link")->assertOk();
        $this->assertNotEmpty($r1->json('sign_token'));

        $this->app['auth']->forgetGuards();
        $r2 = $this->withHeader('Authorization', 'Bearer '.$token)->getJson("/api/v1/proposals/{$p->id}/sign-link")->assertOk();
        $this->assertSame($r1->json('sign_token'), $r2->json('sign_token'));
    }
}
