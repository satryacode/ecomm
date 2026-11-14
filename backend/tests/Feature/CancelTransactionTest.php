<?php

namespace Tests\Feature;

use App\Http\Controllers\TransactionController;
use App\Models\MenuItem;
use App\Models\Transaction;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class CancelTransactionTest extends TestCase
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

    /** Creates a pending transaction through the real endpoint. */
    private function pendingTransaction(array $lines): int
    {
        return $this->postJson('/api/transactions', ['items' => $lines])->assertCreated()->json('data.id');
    }

    public function test_cancelling_sets_status_failed(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng();
        $id = $this->pendingTransaction([['menu_item_id' => $nasi->id, 'quantity' => 2]]);

        $this->postJson("/api/transactions/{$id}/cancel")
            ->assertOk()
            ->assertJsonPath('data.id', $id)
            ->assertJsonPath('data.status', 'failed')
            ->assertJsonPath('data.paid_at', null)
            ->assertJsonPath('data.total', 20000)
            ->assertJsonPath('data.items.0.name', 'Nasi Goreng');

        $transaction = Transaction::find($id);
        $this->assertSame(Transaction::STATUS_FAILED, $transaction->status);
        $this->assertNull($transaction->paid_at);
    }

    public function test_cancelling_does_not_change_stock(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(15);
        $id = $this->pendingTransaction([['menu_item_id' => $nasi->id, 'quantity' => 2]]);

        $this->postJson("/api/transactions/{$id}/cancel")->assertOk();

        $this->assertSame(15, $nasi->fresh()->stock);
    }

    public function test_cancelled_transaction_row_is_kept(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng();
        $id = $this->pendingTransaction([['menu_item_id' => $nasi->id, 'quantity' => 2]]);

        $this->postJson("/api/transactions/{$id}/cancel")->assertOk();

        $this->assertDatabaseHas('transactions', ['id' => $id, 'status' => 'failed', 'total' => 20000]);
        $this->assertDatabaseCount('transactions', 1);
        $this->assertDatabaseHas('transaction_items', ['transaction_id' => $id, 'menu_item_id' => $nasi->id]);
    }

    public function test_cancelling_a_paid_transaction_returns_409(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(15);
        $id = $this->pendingTransaction([['menu_item_id' => $nasi->id, 'quantity' => 2]]);
        $this->postJson("/api/transactions/{$id}/complete")->assertOk();

        $this->postJson("/api/transactions/{$id}/cancel")
            ->assertStatus(409)
            ->assertJsonPath('message', 'Transaksi ini sudah selesai dibayar.');

        $transaction = Transaction::find($id);
        $this->assertSame(Transaction::STATUS_PAID, $transaction->status);
        $this->assertNotNull($transaction->paid_at);
        $this->assertSame(13, $nasi->fresh()->stock);
    }

    public function test_cancelling_twice_returns_409_and_stays_failed(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng();
        $id = $this->pendingTransaction([['menu_item_id' => $nasi->id, 'quantity' => 2]]);

        $this->postJson("/api/transactions/{$id}/cancel")->assertOk();

        $this->postJson("/api/transactions/{$id}/cancel")
            ->assertStatus(409)
            ->assertJsonPath('message', 'Transaksi ini sudah dibatalkan.');

        $this->assertSame(Transaction::STATUS_FAILED, Transaction::find($id)->status);
    }

    public function test_cancel_refuses_when_the_transaction_was_paid_in_the_meantime(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(15);
        $id = $this->pendingTransaction([['menu_item_id' => $nasi->id, 'quantity' => 2]]);

        // In real life two near-simultaneous requests can both read "pending"
        // before complete() commits. A test cannot force that interleaving
        // deterministically over HTTP, so we simulate it: load the model while
        // it is still pending, then pay, then hand the stale copy to cancel().
        $stale = Transaction::find($id);
        $this->assertSame(Transaction::STATUS_PENDING, $stale->status);

        // complete() commits after the stale copy was read.
        $this->postJson("/api/transactions/{$id}/complete")->assertOk();

        $response = app(TransactionController::class)->cancel($stale);

        $this->assertSame(409, $response->getStatusCode());
        $this->assertSame('Transaksi ini sudah selesai dibayar.', $response->getData()->message);

        $transaction = Transaction::find($id);
        $this->assertSame(Transaction::STATUS_PAID, $transaction->status);
        $this->assertNotNull($transaction->paid_at);
    }

    public function test_requires_authentication(): void
    {
        $this->postJson('/api/transactions/1/cancel')->assertUnauthorized();
    }
}
