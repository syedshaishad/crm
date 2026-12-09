<?php

namespace Tests\Unit;

use Modules\Core\Gst\Calculator;
use Tests\TestCase;

class CalculatorTest extends TestCase
{
    public function test_it_rounds_money_to_paisa_precision(): void
    {
        $this->assertSame(100.01, Calculator::money(100.005));
        $this->assertSame(100.0, Calculator::money(99.999));
        $this->assertSame(0.0, Calculator::money(-0.0));
    }

    public function test_it_taxes_each_line_at_its_own_rate_and_spreads_the_discount(): void
    {
        $items = [
            (object) ['amount' => 1000, 'tax_rate' => 18],
            (object) ['amount' => 500, 'tax_rate' => null],
        ];

        $out = Calculator::computeLines($items, 150, 5);

        // Discount spreads pro-rata: 1000/1500 and 500/1500 of 150.
        $this->assertSame(1500.0, $out['subtotal']);
        $this->assertSame(150.0, $out['discount']);
        $this->assertSame(1350.0, $out['taxable']);
        // 900 × 18% = 162, 450 × 5% = 22.5.
        $this->assertSame(184.5, $out['gst']);
    }

    public function test_a_discount_cannot_exceed_the_subtotal(): void
    {
        $out = Calculator::computeLines([(object) ['amount' => 100, 'tax_rate' => 0]], 500, 0);

        $this->assertSame(100.0, $out['discount']);
        $this->assertSame(0.0, $out['taxable']);
    }

    public function test_slabs_group_rates_that_differ_only_in_formatting(): void
    {
        $slabs = Calculator::slabs([
            ['rate' => 18, 'taxable' => 100, 'tax' => 18],
            ['rate' => 18.0, 'taxable' => 50, 'tax' => 9],
        ]);

        $this->assertCount(1, $slabs);
        $this->assertSame(150.0, $slabs[0]['taxable']);
        $this->assertSame(27.0, $slabs[0]['tax']);
    }
}
