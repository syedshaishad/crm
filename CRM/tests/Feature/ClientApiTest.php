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

class ClientApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withoutMiddleware([CheckLicense::class, EnsureInstalled::class, ThrottleRequests::class]);
    }

    public function test_client_detail_includes_its_invoices(): void
    {
        $admin = User::create([
            'name' => 'Admin', 'email' => 'admin@example.test', 'password' => bcrypt('x'), 'role' => 'admin', 'is_active' => true,
        ]);
        $client = Client::create(['name' => 'Acme Traders', 'company' => 'Acme Corp', 'email' => 'a@acme.test']);
        $inv = Invoice::create([
            'number' => 'INV-CL-1', 'client_id' => $client->id, 'issue_date' => now()->toDateString(),
            'status' => 'sent', 'gst_rate' => 0, 'created_by' => $admin->id,
        ]);
        $inv->items()->create(['description' => 'Work', 'qty' => 2, 'rate' => 500, 'amount' => 1000, 'tax_rate' => 0]);
        $inv->recalc();

        $token = $admin->createToken('test', ['*'])->plainTextToken;
        $res = $this->withHeader('Authorization', 'Bearer '.$token)
            ->getJson("/api/v1/clients/{$client->id}")
            ->assertOk()
            ->assertJsonPath('data.name', 'Acme Traders')
            ->assertJsonPath('data.invoices.0.number', 'INV-CL-1')
            ->assertJsonPath('data.invoices.0.status', 'sent');
        $this->assertEqualsWithDelta(1000, $res->json('data.invoices.0.total'), 0.01);
        $this->assertEqualsWithDelta(1000, $res->json('data.billed'), 0.01);
    }

    public function test_client_list_does_not_embed_invoices(): void
    {
        $admin = User::create([
            'name' => 'Admin', 'email' => 'admin@example.test', 'password' => bcrypt('x'), 'role' => 'admin', 'is_active' => true,
        ]);
        $client = Client::create(['name' => 'Acme Traders']);
        $inv = Invoice::create([
            'number' => 'INV-CL-9', 'client_id' => $client->id, 'issue_date' => now()->toDateString(),
            'status' => 'sent', 'gst_rate' => 0, 'created_by' => $admin->id,
        ]);
        $inv->items()->create(['description' => 'Work', 'qty' => 1, 'rate' => 100, 'amount' => 100, 'tax_rate' => 0]);
        $inv->recalc();
        $token = $admin->createToken('test', ['*'])->plainTextToken;

        $res = $this->withHeader('Authorization', 'Bearer '.$token)
            ->getJson('/api/v1/clients')
            ->assertOk()
            ->assertJsonPath('data.0.name', 'Acme Traders');
        // The register payload stays lean: no embedded invoice rows.
        $this->assertStringNotContainsString('INV-CL-9', $res->getContent());
    }
}
