<?php

namespace Tests\Feature;

use App\Http\Middleware\CheckLicense;
use App\Http\Middleware\EnsureInstalled;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Modules\Core\Webhooks\Webhook;
use Modules\Clients\Client;
use Modules\Invoices\Invoice;
use Modules\Invoices\CreditNote;
use Modules\Payments\Payment;
use Modules\Proposals\Proposal;
use Modules\Tasks\Task;
use Tests\TestCase;

class AuditFixesTest extends TestCase
{
    use RefreshDatabase;

    protected function setUp(): void
    {
        parent::setUp();
        $this->withoutMiddleware([CheckLicense::class, EnsureInstalled::class]);
    }

    private function user(string $email, string $role): User
    {
        return User::create([
            'name' => ucfirst($role).' '.$email, 'email' => $email,
            'password' => bcrypt('password'), 'role' => $role, 'is_active' => true,
        ]);
    }

    private function client(string $name = 'Acme'): Client
    {
        return Client::create(['name' => $name, 'company' => $name.' Pvt Ltd', 'email' => strtolower($name).'@example.test']);
    }

    // ------------------------------------------------------------------
    // Webhook URL validation (SSRF)
    // ------------------------------------------------------------------

    public function test_webhook_safe_url_blocks_private_and_internal_targets(): void
    {
        $this->assertTrue(Webhook::safeUrl('https://1.1.1.1/hook'));
        $this->assertFalse(Webhook::safeUrl('http://127.0.0.1/hook'));
        $this->assertFalse(Webhook::safeUrl('http://192.168.1.10/hook'));
        $this->assertFalse(Webhook::safeUrl('http://localhost/hook'));
        $this->assertFalse(Webhook::safeUrl('ftp://hooks.example.com/hook'));
        $this->assertFalse(Webhook::safeUrl('https:///nohost/hook'));
    }

    // ------------------------------------------------------------------
    // Payment scoping follows invoice ownership
    // ------------------------------------------------------------------

    public function test_payment_scoping_follows_invoice_ownership(): void
    {
        $admin = $this->user('admin@example.test', 'admin');
        $staffA = $this->user('a@example.test', 'staff');
        $staffB = $this->user('b@example.test', 'staff');
        $client = $this->client();

        $invoice = Invoice::create([
            'number' => 'INV-AUDIT-1', 'client_id' => $client->id,
            'issue_date' => now()->toDateString(), 'status' => 'sent', 'gst_rate' => 0,
            'created_by' => $staffA->id,
        ]);
        $payment = Payment::create([
            'number' => 'PAY-AUDIT-1', 'invoice_id' => $invoice->id, 'client_id' => $client->id,
            'amount' => 100, 'method' => 'cash', 'paid_on' => now()->toDateString(),
        ]);

        $this->assertTrue($payment->isVisibleTo($staffA));
        $this->assertTrue($payment->isVisibleTo($admin));
        $this->assertFalse($payment->isVisibleTo($staffB));
        $this->assertCount(0, Payment::visibleTo($staffB)->get());
        $this->assertCount(1, Payment::visibleTo($staffA)->get());
        $this->assertCount(1, Payment::visibleTo($admin)->get());
    }

    // ------------------------------------------------------------------
    // Recurring task respawn (monthly = calendar month, no overflow)
    // ------------------------------------------------------------------

    public function test_task_maybe_recur_shifts_monthly_without_calendar_overflow(): void
    {
        $task = Task::create([
            'title' => 'Monthly task', 'status' => 'done', 'recurs' => 'monthly',
            'due_date' => '2026-01-31',
        ]);

        Task::maybeRecur($task, false);

        $respawn = Task::where('id', '!=', $task->id)->where('recurs', 'monthly')->first();
        $this->assertNotNull($respawn);
        $this->assertSame('todo', $respawn->status);
        // 31 Jan + 1 month clamps to 28 Feb, never overflowing to March.
        $this->assertSame('2026-02-28', $respawn->due_date->toDateString());
    }

    // ------------------------------------------------------------------
    // Proposal validity is inclusive on the last day
    // ------------------------------------------------------------------

    public function test_proposal_valid_until_is_inclusive_on_expiry_day(): void
    {
        $client = $this->client();

        $today = Proposal::create([
            'number' => 'PROP-AUDIT-TODAY', 'client_id' => $client->id, 'status' => 'sent',
            'issue_date' => now()->toDateString(), 'valid_until' => now()->toDateString(),
        ]);
        $past = Proposal::create([
            'number' => 'PROP-AUDIT-PAST', 'client_id' => $client->id, 'status' => 'sent',
            'issue_date' => now()->toDateString(), 'valid_until' => now()->subDay()->toDateString(),
        ]);

        $this->assertFalse($today->pastValidity());
        $this->assertTrue($past->pastValidity());
        $this->assertSame('sent', $today->displayStatus());
        $this->assertSame('expired', $past->displayStatus());
    }

    // ------------------------------------------------------------------
    // Credit notes now live in Trash
    // ------------------------------------------------------------------

    public function test_credit_note_is_soft_deleted_and_listed_in_trash(): void
    {
        $admin = $this->user('admin@example.test', 'admin');
        $client = $this->client();

        $note = CreditNote::create([
            'number' => 'CN-AUDIT-1', 'client_id' => $client->id,
            'amount' => 500, 'status' => 'open', 'created_by' => $admin->id,
        ]);
        $note->delete();

        $this->assertSame(0, CreditNote::count());
        $this->assertSame(1, CreditNote::onlyTrashed()->count());
        $this->assertSame('CN-AUDIT-1', CreditNote::onlyTrashed()->first()->number);
    }

    // ------------------------------------------------------------------
    // Invoice deletion cleans up TDS rows
    // ------------------------------------------------------------------

    public function test_invoice_soft_delete_removes_tds_rows(): void
    {
        $client = $this->client();
        $invoice = Invoice::create([
            'number' => 'INV-AUDIT-TDS', 'client_id' => $client->id,
            'issue_date' => now()->toDateString(),
        ]);

        DB::table('tds_entries')->insert([
            'kind' => 'receivable', 'invoice_id' => $invoice->id, 'payment_id' => null,
            'expense_id' => null, 'client_id' => $client->id, 'vendor_name' => null,
            'section' => '194C', 'rate' => 2.0, 'base_amount' => 100, 'amount' => 2,
            'deducted_on' => now()->toDateString(), 'fy' => (string) now()->year,
            'created_at' => now(), 'updated_at' => now(),
        ]);

        $this->assertSame(1, DB::table('tds_entries')->where('invoice_id', $invoice->id)->count());

        $invoice->delete();

        $this->assertSame(0, DB::table('tds_entries')->where('invoice_id', $invoice->id)->count());
    }

    // ------------------------------------------------------------------
    // Payment deletion removes its receivable TDS row
    // ------------------------------------------------------------------

    public function test_payment_delete_removes_tds_entry(): void
    {
        $client = $this->client();
        $invoice = Invoice::create([
            'number' => 'INV-AUDIT-PAY', 'client_id' => $client->id,
            'issue_date' => now()->toDateString(),
        ]);
        $payment = Payment::create([
            'number' => 'PAY-AUDIT-TDS', 'invoice_id' => $invoice->id, 'client_id' => $client->id,
            'amount' => 50, 'method' => 'cash', 'paid_on' => now()->toDateString(),
        ]);

        DB::table('tds_entries')->insert([
            'kind' => 'receivable', 'invoice_id' => $invoice->id, 'payment_id' => $payment->id,
            'expense_id' => null, 'client_id' => $client->id, 'vendor_name' => null,
            'section' => '194C', 'rate' => 2.0, 'base_amount' => 52, 'amount' => 2,
            'deducted_on' => now()->toDateString(), 'fy' => (string) now()->year,
            'created_at' => now(), 'updated_at' => now(),
        ]);

        $this->assertSame(1, DB::table('tds_entries')->where('payment_id', $payment->id)->count());

        $payment->delete();

        $this->assertSame(0, DB::table('tds_entries')->where('payment_id', $payment->id)->count());
    }
}
