<?php

namespace Tests\Feature;

use App\Models\MenuItem;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\Hash;
use Tests\TestCase;

class SeederTest extends TestCase
{
    use RefreshDatabase;

    public function test_seeds_22_menu_items_with_12_food_and_10_drink(): void
    {
        $this->seed();

        $this->assertSame(22, MenuItem::count());
        $this->assertSame(12, MenuItem::where('category', 'food')->count());
        $this->assertSame(10, MenuItem::where('category', 'drink')->count());
    }

    public function test_seeds_one_cashier_account(): void
    {
        $this->seed();

        $this->assertSame(1, User::count());
        $this->assertSame('kasir', User::first()->username);
        $this->assertTrue(Hash::check('kasir123', User::first()->password));
    }

    public function test_seeds_paid_transactions_dated_today_and_earlier(): void
    {
        $this->seed();

        $transactions = Transaction::all();
        $this->assertGreaterThan(0, $transactions->count());

        // Every sample row must be paid with a real paid_at,
        // because the history screen filters on paid_at.
        foreach ($transactions as $transaction) {
            $this->assertSame('paid', $transaction->status);
            $this->assertNotNull($transaction->paid_at);
        }

        $this->assertTrue($transactions->contains(fn ($t) => $t->paid_at->isToday()));
        $this->assertTrue($transactions->contains(fn ($t) => $t->paid_at->isYesterday()));
        $this->assertTrue($transactions->contains(fn ($t) => $t->paid_at->lt(today()->subDay())));

        // Each total must equal the sum of its items' subtotals.
        foreach ($transactions as $transaction) {
            $this->assertSame($transaction->items->sum('subtotal'), $transaction->total);
        }
    }

    public function test_seeded_menu_prices_match_spec(): void
    {
        $this->seed();

        $this->assertSame(10000, MenuItem::where('name', 'Nasi Goreng')->value('price'));
        $this->assertSame(3000, MenuItem::where('name', 'Es Teh Manis')->value('price'));
        $this->assertSame(10000, MenuItem::where('name', 'Jus Alpukat')->value('price'));
    }
}
