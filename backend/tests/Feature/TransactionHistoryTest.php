<?php

namespace Tests\Feature;

use App\Models\MenuItem;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class TransactionHistoryTest extends TestCase
{
    use RefreshDatabase;

    private function loginAsCashier(): void
    {
        Sanctum::actingAs(User::create([
            'name' => 'Kasir Kantin',
            'username' => 'kasir',
            'email' => 'kasir@example.test',
            'password' => 'kasir123',
        ]));
    }

    /**
     * Inserts a transaction with one line (1 x Nasi Goreng) worth $total.
     * $paidAt is local Asia/Jakarta time, the same as the app stores it.
     */
    private function makeTransaction(string $status, int $total, ?string $paidAt): Transaction
    {
        $menuItem = MenuItem::firstOrCreate(
            ['name' => 'Nasi Goreng'],
            ['category' => 'food', 'price' => 10000, 'stock' => 15],
        );

        $transaction = Transaction::create(['status' => $status, 'total' => $total, 'paid_at' => $paidAt]);
        $transaction->items()->create([
            'menu_item_id' => $menuItem->id,
            'quantity' => 1,
            'price' => $total,
            'subtotal' => $total,
        ]);

        return $transaction;
    }

    public function test_each_listed_transaction_carries_its_paid_at(): void
    {
        $this->loginAsCashier();
        $this->makeTransaction('paid', 10000, '2026-11-12 08:00:00');

        $paidAt = $this->getJson('/api/transactions?date=2026-11-12')
            ->assertOk()
            ->json('data.transactions.0.paid_at');

        $this->assertNotNull($paidAt);
        $this->assertStringContainsString('2026-11-12T08:00:00', $paidAt);
    }

    public function test_returns_total_income_and_count_for_the_date(): void
    {
        $this->loginAsCashier();
        $this->makeTransaction('paid', 10000, '2026-11-12 08:00:00');
        $this->makeTransaction('paid', 25000, '2026-11-12 12:30:00');
        $this->makeTransaction('paid', 7000, '2026-11-11 12:00:00'); // another day

        $this->getJson('/api/transactions?date=2026-11-12')
            ->assertOk()
            ->assertJsonPath('data.date', '2026-11-12')
            ->assertJsonPath('data.total_income', 35000)
            ->assertJsonPath('data.transaction_count', 2)
            ->assertJsonCount(2, 'data.transactions');
    }

    public function test_excludes_failed_transactions_from_list_and_totals(): void
    {
        $this->loginAsCashier();
        $this->makeTransaction('paid', 10000, '2026-11-12 09:00:00');
        $this->makeTransaction('failed', 99000, null);

        $this->getJson('/api/transactions?date=2026-11-12')
            ->assertOk()
            ->assertJsonPath('data.total_income', 10000)
            ->assertJsonPath('data.transaction_count', 1)
            ->assertJsonCount(1, 'data.transactions')
            ->assertJsonMissing(['status' => 'failed']);
    }

    public function test_excludes_pending_transactions_from_list_and_totals(): void
    {
        $this->loginAsCashier();
        $this->makeTransaction('paid', 10000, '2026-11-12 09:00:00');
        $this->makeTransaction('pending', 99000, null);

        $this->getJson('/api/transactions?date=2026-11-12')
            ->assertOk()
            ->assertJsonPath('data.total_income', 10000)
            ->assertJsonPath('data.transaction_count', 1)
            ->assertJsonCount(1, 'data.transactions')
            ->assertJsonMissing(['status' => 'pending']);
    }

    public function test_returns_zeros_for_a_date_with_no_transactions(): void
    {
        $this->loginAsCashier();

        $this->getJson('/api/transactions?date=2026-11-12')
            ->assertOk()
            ->assertExactJson(['data' => [
                'date' => '2026-11-12',
                'total_income' => 0,
                'transaction_count' => 0,
                'transactions' => [],
            ]]);
    }

    public function test_defaults_to_today_when_date_is_omitted(): void
    {
        $this->loginAsCashier();
        $today = now()->format('Y-m-d'); // now() is Asia/Jakarta
        $this->makeTransaction('paid', 12000, now()->format('Y-m-d H:i:s'));
        $this->makeTransaction('paid', 5000, now()->subDays(2)->format('Y-m-d H:i:s'));

        $this->getJson('/api/transactions')
            ->assertOk()
            ->assertJsonPath('data.date', $today)
            ->assertJsonPath('data.total_income', 12000)
            ->assertJsonPath('data.transaction_count', 1);
    }

    public function test_includes_paid_rows_later_today_than_the_current_time(): void
    {
        // Seeded sample data has paid rows at 08:00, 10:00 and 12:00 today, which
        // may be in the future when seeded in the morning. They must still show.
        $this->loginAsCashier();
        $today = now()->format('Y-m-d');
        $this->makeTransaction('paid', 8000, $today.' 23:59:00');

        $this->getJson('/api/transactions')
            ->assertOk()
            ->assertJsonPath('data.transaction_count', 1);
    }

    public function test_rejects_a_malformed_date_with_422(): void
    {
        $this->loginAsCashier();

        $this->getJson('/api/transactions?date=12-11-2026')
            ->assertStatus(422)
            ->assertJsonValidationErrors('date')
            ->assertJsonPath('errors.date.0', 'Tanggal harus berformat TTTT-BB-HH, contoh 2026-11-12.');
    }

    public function test_includes_transaction_items_in_each_row(): void
    {
        $this->loginAsCashier();
        $this->makeTransaction('paid', 10000, '2026-11-12 09:00:00');

        $this->getJson('/api/transactions?date=2026-11-12')
            ->assertOk()
            ->assertJsonPath('data.transactions.0.status', 'paid')
            ->assertJsonPath('data.transactions.0.total', 10000)
            ->assertJsonPath('data.transactions.0.items.0.name', 'Nasi Goreng')
            ->assertJsonPath('data.transactions.0.items.0.quantity', 1)
            ->assertJsonPath('data.transactions.0.items.0.subtotal', 10000);
    }

    public function test_lists_the_newest_sale_first(): void
    {
        $this->loginAsCashier();
        $morning = $this->makeTransaction('paid', 10000, '2026-11-12 08:00:00');
        $afternoon = $this->makeTransaction('paid', 10000, '2026-11-12 13:42:00');
        // Inserted last but paid earlier: order must follow paid_at, not id.
        $earlier = $this->makeTransaction('paid', 10000, '2026-11-12 09:00:00');
        // Same second as $afternoon: the higher id comes first.
        $sameSecond = $this->makeTransaction('paid', 10000, '2026-11-12 13:42:00');

        $this->getJson('/api/transactions?date=2026-11-12')
            ->assertOk()
            ->assertJsonPath('data.transactions.0.id', $sameSecond->id)
            ->assertJsonPath('data.transactions.1.id', $afternoon->id)
            ->assertJsonPath('data.transactions.2.id', $earlier->id)
            ->assertJsonPath('data.transactions.3.id', $morning->id);
    }

    public function test_an_empty_date_falls_back_to_today(): void
    {
        $this->loginAsCashier();
        $this->makeTransaction('paid', 12000, now()->format('Y-m-d H:i:s'));

        $this->getJson('/api/transactions?date=')
            ->assertOk()
            ->assertJsonPath('data.date', now()->format('Y-m-d'))
            ->assertJsonPath('data.transaction_count', 1);
    }

    public function test_runs_a_fixed_number_of_queries_however_many_sales_there_are(): void
    {
        $this->loginAsCashier();
        foreach (range(1, 5) as $i) {
            $this->makeTransaction('paid', 1000 * $i, '2026-11-12 10:0'.$i.':00');
        }

        // Count only the history queries, so Sanctum's own lookups cannot make
        // this brittle: transactions, transaction_items, menu_items. More than
        // three would mean an N+1 has crept in.
        $queries = [];
        DB::listen(function ($query) use (&$queries) {
            if (str_contains($query->sql, '`transactions`')
                || str_contains($query->sql, '`transaction_items`')
                || str_contains($query->sql, '`menu_items`')) {
                $queries[] = $query->sql;
            }
        });

        $this->getJson('/api/transactions?date=2026-11-12')->assertOk();

        $this->assertCount(3, $queries);
    }

    public function test_requires_authentication(): void
    {
        $this->getJson('/api/transactions?date=2026-11-12')->assertUnauthorized();
    }

    public function test_app_timezone_is_asia_jakarta(): void
    {
        // Protects the daily sales summary: with a 'UTC' app timezone, the default
        // date (now()) and every paid_at the app writes would be 7 hours off, so
        // sales after 17:00 WIB would land on the next day.
        $this->assertSame('Asia/Jakarta', config('app.timezone'));
        $this->assertSame('Asia/Jakarta', now()->timezone->getName());
    }

    public function test_transaction_paid_late_at_night_wib_counts_on_that_local_date(): void
    {
        // Pins that the day filter compares local wall-clock values and performs
        // no conversion: 23:30 on 2026-11-12 stays on 2026-11-12. It does NOT test
        // the app timezone (the fixture and the filter are both local strings, so
        // it passes under UTC too); test_app_timezone_is_asia_jakarta guards that.
        $this->loginAsCashier();
        $late = $this->makeTransaction('paid', 18000, '2026-11-12 23:30:00');

        $this->getJson('/api/transactions?date=2026-11-12')
            ->assertOk()
            ->assertJsonPath('data.total_income', 18000)
            ->assertJsonPath('data.transaction_count', 1)
            ->assertJsonPath('data.transactions.0.id', $late->id);

        $this->getJson('/api/transactions?date=2026-11-13')
            ->assertOk()
            ->assertJsonPath('data.total_income', 0)
            ->assertJsonPath('data.transaction_count', 0)
            ->assertJsonCount(0, 'data.transactions');
    }

    public function test_transaction_paid_just_after_midnight_wib_counts_on_the_new_local_date(): void
    {
        // Mirror case: 00:30 on 2026-11-13 stays on 2026-11-13. Same limit as above:
        // this pins the filter's lack of conversion, not the app timezone.
        $this->loginAsCashier();
        $early = $this->makeTransaction('paid', 22000, '2026-11-13 00:30:00');

        $this->getJson('/api/transactions?date=2026-11-13')
            ->assertOk()
            ->assertJsonPath('data.total_income', 22000)
            ->assertJsonPath('data.transaction_count', 1)
            ->assertJsonPath('data.transactions.0.id', $early->id);

        $this->getJson('/api/transactions?date=2026-11-12')
            ->assertOk()
            ->assertJsonPath('data.total_income', 0)
            ->assertJsonPath('data.transaction_count', 0)
            ->assertJsonCount(0, 'data.transactions');
    }

    public function test_the_two_sides_of_midnight_do_not_leak_into_each_others_totals(): void
    {
        $this->loginAsCashier();
        $this->makeTransaction('paid', 18000, '2026-11-12 23:30:00');
        $this->makeTransaction('paid', 22000, '2026-11-13 00:30:00');

        $this->getJson('/api/transactions?date=2026-11-12')
            ->assertJsonPath('data.total_income', 18000)
            ->assertJsonPath('data.transaction_count', 1);
        $this->getJson('/api/transactions?date=2026-11-13')
            ->assertJsonPath('data.total_income', 22000)
            ->assertJsonPath('data.transaction_count', 1);
    }
}
