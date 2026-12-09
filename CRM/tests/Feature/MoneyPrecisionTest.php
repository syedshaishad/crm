<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Str;
use Modules\Clients\Client;
use Modules\Invoices\Invoice;
use Modules\Payments\Payment;
use Tests\TestCase;

class MoneyPrecisionTest extends TestCase
{
    use RefreshDatabase;

    private function invoice(): Invoice
    {
        $client = Client::create(['name' => 'Precision Client', 'status' => 'active']);

        $inv = Invoice::create([
            'number' => 'INV-TEST-1',
            'client_id' => $client->id,
            'issue_date' => now()->toDateString(),
            'due_date' => now()->addDays(7)->toDateString(),
            'status' => 'sent',
            'gst_rate' => 18,
            'place_of_supply' => 'Karnataka',
            'currency' => 'INR',
            'exchange_rate' => 1,
            'public_token' => Str::random(32),
        ]);

        $inv->items()->create([
            'description' => 'Consulting',
            'qty' => 1,
            'rate' => 1000,
            'amount' => 1000,
            'tax_rate' => 18,
        ]);
        $inv->recalc();

        return $inv->refresh();
    }

    private function pay(Invoice $inv, float $amount, string $number): Payment
    {
        return Payment::create([
            'number' => $number,
            'invoice_id' => $inv->id,
            'client_id' => $inv->client_id,
            'amount' => $amount,
            'method' => 'cash',
            'paid_on' => now()->toDateString(),
            'public_token' => Str::random(32),
        ]);
    }

    public function test_invoice_totals_are_rounded_to_paisa(): void
    {
        $inv = $this->invoice();

        $this->assertSame(1000.0, (float) $inv->subtotal);
        $this->assertSame(180.0, (float) $inv->gst_amount);
        $this->assertSame(1180.0, (float) $inv->total);
        $this->assertSame(1180.0, $inv->balance());
    }

    public function test_payments_roll_the_status_from_sent_to_partial_to_paid(): void
    {
        $inv = $this->invoice();
        $this->assertSame('sent', $inv->status);

        $this->pay($inv, 590, 'PAY-TEST-1');
        $inv->refresh();
        $this->assertSame('partial', $inv->status);
        $this->assertSame(590.0, (float) $inv->paid_amount);
        $this->assertSame(590.0, $inv->balance());

        $this->pay($inv, 590, 'PAY-TEST-2');
        $inv->refresh();
        $this->assertSame('paid', $inv->status);
        $this->assertSame(1180.0, (float) $inv->paid_amount);
        $this->assertSame(0.0, $inv->balance());
    }

    public function test_payment_amounts_are_stored_at_two_decimals(): void
    {
        $inv = $this->invoice();
        $payment = $this->pay($inv, 10.999, 'PAY-TEST-3');

        $this->assertSame(11.0, (float) $payment->fresh()->amount);
        $this->assertSame(11.0, (float) $inv->fresh()->paid_amount);
    }

    public function test_partial_payments_keep_paisa_amounts_exact(): void
    {
        $inv = $this->invoice();
        $this->pay($inv, 0.01, 'PAY-TEST-4');
        $this->pay($inv, 0.02, 'PAY-TEST-5');

        $this->assertSame(0.03, (float) $inv->fresh()->paid_amount);
        $this->assertSame(1179.97, $inv->fresh()->balance());
    }
}
