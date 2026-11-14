<?php

namespace Tests\Feature;

use App\Models\MenuItem;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class CompleteTransactionTest extends TestCase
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

    private function nasiGoreng(int $stock = 15): MenuItem
    {
        return MenuItem::create(['name' => 'Nasi Goreng', 'category' => 'food', 'price' => 10000, 'stock' => $stock]);
    }

    private function esTeh(int $stock = 40): MenuItem
    {
        return MenuItem::create(['name' => 'Es Teh Manis', 'category' => 'drink', 'price' => 3000, 'stock' => $stock]);
    }

    /** Creates a pending transaction through the real endpoint. */
    private function pendingTransaction(array $lines): int
    {
        return $this->postJson('/api/transactions', ['items' => $lines])->assertCreated()->json('data.id');
    }

    public function test_completing_sets_status_paid_and_paid_at(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng();
        $id = $this->pendingTransaction([['menu_item_id' => $nasi->id, 'quantity' => 2]]);

        $this->postJson("/api/transactions/{$id}/complete")
            ->assertOk()
            ->assertJsonPath('data.id', $id)
            ->assertJsonPath('data.status', 'paid')
            ->assertJsonPath('data.total', 20000)
            ->assertJsonPath('data.items.0.name', 'Nasi Goreng');

        $transaction = Transaction::find($id);
        $this->assertSame(Transaction::STATUS_PAID, $transaction->status);
        $this->assertNotNull($transaction->paid_at);
    }

    public function test_completing_decrements_stock_by_purchased_quantity(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(15);
        $teh = $this->esTeh(40);
        $id = $this->pendingTransaction([
            ['menu_item_id' => $nasi->id, 'quantity' => 2],
            ['menu_item_id' => $teh->id, 'quantity' => 3],
        ]);

        $this->postJson("/api/transactions/{$id}/complete")->assertOk();

        $this->assertSame(13, $nasi->fresh()->stock);
        $this->assertSame(37, $teh->fresh()->stock);
    }

    public function test_completing_twice_does_not_decrement_stock_again(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(15);
        $id = $this->pendingTransaction([['menu_item_id' => $nasi->id, 'quantity' => 2]]);

        $this->postJson("/api/transactions/{$id}/complete")->assertOk();
        $this->postJson("/api/transactions/{$id}/complete")
            ->assertStatus(409)
            ->assertJsonPath('message', 'Transaksi ini sudah selesai dibayar.');

        $this->assertSame(13, $nasi->fresh()->stock);
    }

    public function test_completing_a_failed_transaction_returns_409(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(15);
        $id = $this->pendingTransaction([['menu_item_id' => $nasi->id, 'quantity' => 2]]);
        Transaction::where('id', $id)->update(['status' => Transaction::STATUS_FAILED]);

        $this->postJson("/api/transactions/{$id}/complete")
            ->assertStatus(409)
            ->assertJsonPath('message', 'Transaksi ini sudah dibatalkan.');

        $this->assertSame(15, $nasi->fresh()->stock);
        $this->assertSame(Transaction::STATUS_FAILED, Transaction::find($id)->status);
    }

    public function test_stock_recheck_failure_leaves_status_pending_and_stock_untouched(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(15);
        $teh = $this->esTeh(40);
        $id = $this->pendingTransaction([
            ['menu_item_id' => $nasi->id, 'quantity' => 2],
            ['menu_item_id' => $teh->id, 'quantity' => 3],
        ]);

        // Stock drops behind the transaction's back; only Nasi Goreng is short.
        $nasi->update(['stock' => 1]);

        $this->postJson("/api/transactions/{$id}/complete")->assertStatus(409);

        $transaction = Transaction::find($id);
        $this->assertSame(Transaction::STATUS_PENDING, $transaction->status);
        $this->assertNull($transaction->paid_at);
        // The item that was fine is not decremented either: no partial fulfilment.
        $this->assertSame(1, $nasi->fresh()->stock);
        $this->assertSame(40, $teh->fresh()->stock);
    }

    public function test_stock_recheck_failure_response_names_item_and_available_stock(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(15);
        $teh = $this->esTeh(40);
        $id = $this->pendingTransaction([
            ['menu_item_id' => $nasi->id, 'quantity' => 2],
            ['menu_item_id' => $teh->id, 'quantity' => 3],
        ]);
        $nasi->update(['stock' => 1]);
        $teh->update(['stock' => 0]);

        $this->postJson("/api/transactions/{$id}/complete")
            ->assertStatus(409)
            ->assertJsonPath('message', 'Stok tidak cukup untuk Nasi Goreng dan Es Teh Manis. Pembayaran belum bisa diselesaikan.')
            ->assertJsonCount(2, 'items')
            ->assertJsonFragment(['name' => 'Nasi Goreng', 'requested' => 2, 'available' => 1])
            ->assertJsonFragment(['name' => 'Es Teh Manis', 'requested' => 3, 'available' => 0]);
    }

    public function test_stock_never_goes_negative(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(5);
        $id = $this->pendingTransaction([['menu_item_id' => $nasi->id, 'quantity' => 5]]);
        $nasi->update(['stock' => 3]);

        $this->postJson("/api/transactions/{$id}/complete")->assertStatus(409);

        $this->assertSame(3, $nasi->fresh()->stock);
    }

    public function test_duplicate_lines_are_merged_then_rechecked_and_decremented_as_one_total(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(15);
        $id = $this->pendingTransaction([
            ['menu_item_id' => $nasi->id, 'quantity' => 2],
            ['menu_item_id' => $nasi->id, 'quantity' => 3],
        ]);

        // Stock 4 is enough for either line alone but not for the merged 5.
        $nasi->update(['stock' => 4]);
        $this->postJson("/api/transactions/{$id}/complete")
            ->assertStatus(409)
            ->assertJsonFragment(['name' => 'Nasi Goreng', 'requested' => 5, 'available' => 4]);

        $nasi->update(['stock' => 15]);
        $this->postJson("/api/transactions/{$id}/complete")->assertOk();
        $this->assertSame(10, $nasi->fresh()->stock);
    }

    public function test_database_rejects_two_rows_for_the_same_item_in_one_transaction(): void
    {
        $nasi = $this->nasiGoreng();
        $transaction = Transaction::create(['total' => 0]);
        $line = ['menu_item_id' => $nasi->id, 'quantity' => 1, 'price' => 10000, 'subtotal' => 10000];

        $transaction->items()->create($line);

        try {
            $transaction->items()->create($line);
            $this->fail('The duplicate row should have been rejected.');
        } catch (\Illuminate\Database\QueryException $e) {
            // 23000 = integrity constraint violation (the unique index).
            $this->assertSame('23000', $e->getCode());
        }
    }

    public function test_unknown_transaction_returns_404(): void
    {
        $this->loginAsCashier();

        $this->postJson('/api/transactions/999/complete')->assertNotFound();
    }

    public function test_requires_authentication(): void
    {
        $this->postJson('/api/transactions/1/complete')->assertUnauthorized();
    }
}
