<?php

namespace Tests\Feature;

use App\Http\Middleware\CheckLicense;
use App\Http\Middleware\EnsureInstalled;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Routing\Middleware\ThrottleRequests;
use Modules\Clients\Client;
use Modules\Invoices\Invoice;
use Tests\TestCase;

class InvoicePublicLinkTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withoutMiddleware([CheckLicense::class, EnsureInstalled::class, ThrottleRequests::class]);
    }

    private function user(string $email): User
    {
        return User::create([
            'name' => $email, 'email' => $email, 'password' => bcrypt('x'), 'role' => 'staff', 'is_active' => true,
        ]);
    }

    private function invoice(User $owner): Invoice
    {
        $client = Client::create(['name' => 'Acme']);
        $inv = Invoice::create([
            'number' => 'INV-PL-1', 'client_id' => $client->id, 'issue_date' => now()->toDateString(),
            'status' => 'sent', 'gst_rate' => 0, 'created_by' => $owner->id, 'public_token' => 'inv-tok-1',
        ]);
        $inv->items()->create(['description' => 'Work', 'qty' => 1, 'rate' => 100, 'amount' => 100, 'tax_rate' => 0]);
        $inv->recalc();

        return $inv->fresh();
    }

    public function test_owner_can_fetch_the_public_link(): void
    {
        $owner = $this->user('owner@example.test');
        $inv = $this->invoice($owner);
        $token = $owner->createToken('test', ['*'])->plainTextToken;

        $this->withHeader('Authorization', 'Bearer '.$token)
            ->getJson("/api/v1/invoices/{$inv->id}/public-link")
            ->assertOk()
            ->assertJsonPath('url', url('/invoices/view/inv-tok-1'));
    }

    public function test_another_staff_member_cannot_fetch_it(): void
    {
        $owner = $this->user('owner@example.test');
        $other = $this->user('other@example.test');
        $inv = $this->invoice($owner);
        $token = $other->createToken('test', ['*'])->plainTextToken;

        $this->withHeader('Authorization', 'Bearer '.$token)
            ->getJson("/api/v1/invoices/{$inv->id}/public-link")
            ->assertStatus(403);
    }
}
