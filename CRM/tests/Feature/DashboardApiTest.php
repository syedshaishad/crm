<?php

namespace Tests\Feature;

use App\Http\Middleware\CheckLicense;
use App\Http\Middleware\EnsureInstalled;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Modules\Clients\Client;
use Modules\Invoices\Invoice;
use Modules\Payments\Payment;
use Tests\TestCase;

class DashboardApiTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withoutMiddleware([CheckLicense::class, EnsureInstalled::class]);
    }

    private function user(string $email, string $role = 'admin', array $extra = []): User
    {
        return User::create(array_merge([
            'name' => $email, 'email' => $email, 'password' => bcrypt('x'), 'role' => $role, 'is_active' => true,
        ], $extra));
    }

    private function token(User $u): string
    {
        return $u->createToken('test', ['*'])->plainTextToken;
    }

    public function test_dashboard_requires_auth(): void
    {
        $this->getJson('/api/v1/dashboard')->assertStatus(401);
    }

    public function test_dashboard_returns_the_expected_shape(): void
    {
        $admin = $this->user('admin@example.test');
        $this->withHeader('Authorization', 'Bearer '.$this->token($admin))->getJson('/api/v1/dashboard')
            ->assertOk()
            ->assertJsonStructure([
                'stats' => ['clients', 'projects', 'open_tasks', 'unpaid_invoices', 'billed', 'collected', 'outstanding', 'overdue', 'collection_rate', 'expenses', 'pipeline'],
                'trend' => [['label', 'revenue', 'expenses']],
                'recent_invoices', 'overdue_invoices', 'due_tasks',
            ]);
    }

    public function test_invoice_money_is_scoped_to_the_signed_in_staff(): void
    {
        $a = $this->user('a@example.test', 'staff');
        $b = $this->user('b@example.test', 'staff');
        $client = Client::create(['name' => 'Acme']);
        $inv = Invoice::create(['number' => 'INV-D1', 'client_id' => $client->id, 'issue_date' => now()->toDateString(), 'status' => 'sent', 'gst_rate' => 0, 'created_by' => $a->id]);
        $inv->items()->create(['description' => 'Work', 'qty' => 1, 'rate' => 100, 'amount' => 100, 'tax_rate' => 0]);
        $inv->recalc();
        Payment::create(['number' => 'PAY-D1', 'invoice_id' => $inv->id, 'client_id' => $client->id, 'amount' => 40, 'method' => 'cash', 'paid_on' => now()->toDateString()]);

        $resA = $this->withHeader('Authorization', 'Bearer '.$this->token($a))->getJson('/api/v1/dashboard')->assertOk();
        $this->assertEqualsWithDelta(100, $resA->json('stats.billed'), 0.01);
        $this->assertEqualsWithDelta(40, $resA->json('stats.collected'), 0.01);
        $this->assertEqualsWithDelta(60, $resA->json('stats.outstanding'), 0.01);

        // The guard caches the first request's user inside one test.
        $this->app['auth']->forgetGuards();

        $resB = $this->withHeader('Authorization', 'Bearer '.$this->token($b))->getJson('/api/v1/dashboard')->assertOk();
        $this->assertEqualsWithDelta(0, $resB->json('stats.billed'), 0.01);
        $this->assertEqualsWithDelta(0, $resB->json('stats.collected'), 0.01);
    }

    public function test_module_gated_figures_are_hidden_without_permission(): void
    {
        $u = $this->user('limited@example.test', 'staff', ['permissions' => ['billing' => 'none', 'sales' => 'none']]);

        $res = $this->withHeader('Authorization', 'Bearer '.$this->token($u))->getJson('/api/v1/dashboard')->assertOk();

        $this->assertArrayNotHasKey('expenses', $res->json('stats'));
        $this->assertArrayNotHasKey('pipeline', $res->json('stats'));
    }
}
