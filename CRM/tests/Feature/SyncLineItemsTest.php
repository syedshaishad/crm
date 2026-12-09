<?php

namespace Tests\Feature;

use Illuminate\Foundation\Testing\RefreshDatabase;
use Modules\Clients\Client;
use Modules\Invoices\Invoice;
use Tests\TestCase;

class SyncLineItemsTest extends TestCase
{
    use RefreshDatabase;

    private function invoice(): Invoice
    {
        $client = Client::create(['name' => 'Lines Client', 'status' => 'active']);
        $inv = Invoice::create([
            'number' => 'INV-LINES-1', 'client_id' => $client->id,
            'issue_date' => now()->toDateString(), 'due_date' => now()->addDays(7)->toDateString(),
            'status' => 'draft', 'gst_rate' => 0, 'place_of_supply' => 'Karnataka',
            'currency' => 'INR', 'exchange_rate' => 1, 'public_token' => 'lines-token',
        ]);
        $inv->items()->create(['description' => 'Keep me', 'qty' => 1, 'rate' => 100, 'amount' => 100]);
        $inv->items()->create(['description' => 'Remove me', 'qty' => 1, 'rate' => 50, 'amount' => 50]);

        return $inv;
    }

    public function test_it_updates_kept_lines_deletes_removed_and_creates_new(): void
    {
        $inv = $this->invoice();
        [$keep, $drop] = $inv->items()->orderBy('id')->get()->all();

        sync_line_items(
            fn () => $inv->items(),
            [$keep->id => ['description' => 'Kept, edited', 'qty' => 2, 'rate' => 100], $drop->id => ['description' => 'Remove me', 'qty' => 1, 'rate' => 50]],
            [$drop->id],
            [['description' => 'Brand new', 'qty' => 3, 'rate' => 10]],
            fn ($it) => ['description' => $it['description'], 'qty' => $it['qty'], 'rate' => $it['rate'], 'amount' => $it['qty'] * $it['rate']]
        );

        $items = $inv->items()->orderBy('id')->get();
        $this->assertCount(2, $items);
        $this->assertSame('Kept, edited', $items[0]->description);
        $this->assertSame(200.0, (float) $items[0]->amount);
        $this->assertSame('Brand new', $items[1]->description);
        $this->assertSame(30.0, (float) $items[1]->amount);
    }

    public function test_it_ignores_existing_ids_that_no_longer_belong_to_the_document(): void
    {
        $inv = $this->invoice();
        $before = $inv->items()->count();

        sync_line_items(fn () => $inv->items(), [99999 => ['description' => 'Ghost', 'qty' => 1, 'rate' => 1]], [], [], fn ($it) => $it);

        $this->assertSame($before, $inv->items()->count());
    }

    public function test_the_payload_sees_the_existing_line_on_update_only(): void
    {
        $inv = $this->invoice();
        $keep = $inv->items()->orderBy('id')->first();
        $seen = [];

        sync_line_items(fn () => $inv->items(), [$keep->id => ['description' => 'x', 'qty' => 1, 'rate' => 1]], [], [['description' => 'y', 'qty' => 1, 'rate' => 1]], function ($it, $line) use (&$seen) {
            $seen[] = $line?->id;

            return ['description' => $it['description'], 'qty' => $it['qty'], 'rate' => $it['rate'], 'amount' => $it['qty'] * $it['rate']];
        });

        $this->assertSame([$keep->id, null], $seen);
    }
}
