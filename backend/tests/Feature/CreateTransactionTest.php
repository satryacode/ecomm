<?php

namespace Tests\Feature;

use App\Models\MenuItem;
use App\Models\Transaction;
use App\Models\TransactionItem;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class CreateTransactionTest extends TestCase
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

    public function test_creates_pending_transaction_with_server_computed_total(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng();
        $teh = $this->esTeh();

        $response = $this->postJson('/api/transactions', [
            'items' => [
                ['menu_item_id' => $nasi->id, 'quantity' => 2],
                ['menu_item_id' => $teh->id, 'quantity' => 1],
            ],
            // The client tries to cheat; the server must ignore this.
            'total' => 1,
        ]);

        $response->assertCreated()
            ->assertJsonPath('data.status', 'pending')
            ->assertJsonPath('data.paid_at', null)
            ->assertJsonPath('data.total', 23000)
            ->assertJsonCount(2, 'data.items')
            ->assertJsonPath('data.items.0.menu_item_id', $nasi->id)
            ->assertJsonPath('data.items.0.name', 'Nasi Goreng')
            ->assertJsonPath('data.items.0.quantity', 2)
            ->assertJsonPath('data.items.0.price', 10000)
            ->assertJsonPath('data.items.0.subtotal', 20000)
            ->assertJsonPath('data.items.1.subtotal', 3000);

        $transaction = Transaction::findOrFail($response->json('data.id'));
        $this->assertSame('pending', $transaction->status);
        $this->assertSame(23000, $transaction->total);
        $this->assertNull($transaction->paid_at);
    }

    public function test_does_not_change_stock(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(15);

        $this->postJson('/api/transactions', [
            'items' => [['menu_item_id' => $nasi->id, 'quantity' => 5]],
        ])->assertCreated();

        // Re-read from the database: the model instance above would still say 15.
        $this->assertSame(15, MenuItem::find($nasi->id)->stock);
    }

    public function test_copies_current_price_onto_transaction_item(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng();

        $response = $this->postJson('/api/transactions', [
            'items' => [['menu_item_id' => $nasi->id, 'quantity' => 2, 'price' => 1]],
        ])->assertCreated();

        // The price changes after the sale; the recorded line must keep the old one.
        $nasi->update(['price' => 12000]);

        $line = TransactionItem::where('transaction_id', $response->json('data.id'))->firstOrFail();
        $this->assertSame(10000, $line->price);
        $this->assertSame(20000, $line->subtotal);
    }

    public function test_rejects_quantity_above_stock_with_422_naming_the_item(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(3);

        $response = $this->postJson('/api/transactions', [
            'items' => [['menu_item_id' => $nasi->id, 'quantity' => 4]],
        ]);

        $response->assertUnprocessable();
        $message = $response->json('errors.items.0');
        $this->assertStringContainsString('Nasi Goreng', $message);
        $this->assertStringContainsString('3', $message);
        $this->assertSame(0, Transaction::count());
        $this->assertSame(3, MenuItem::find($nasi->id)->stock);
    }

    public function test_rejects_zero_quantity(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng();

        $this->postJson('/api/transactions', [
            'items' => [['menu_item_id' => $nasi->id, 'quantity' => 0]],
        ])->assertUnprocessable()->assertJsonValidationErrors(['items.0.quantity']);
    }

    public function test_rejects_negative_quantity(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng();

        $this->postJson('/api/transactions', [
            'items' => [['menu_item_id' => $nasi->id, 'quantity' => -1]],
        ])->assertUnprocessable()->assertJsonValidationErrors(['items.0.quantity']);
    }

    public function test_rejects_empty_items_array(): void
    {
        $this->loginAsCashier();

        $this->postJson('/api/transactions', ['items' => []])
            ->assertUnprocessable()
            ->assertJsonValidationErrors(['items']);
    }

    public function test_rejects_unknown_menu_item_id(): void
    {
        $this->loginAsCashier();

        $this->postJson('/api/transactions', [
            'items' => [['menu_item_id' => 9999, 'quantity' => 1]],
        ])->assertUnprocessable()->assertJsonValidationErrors(['items.0.menu_item_id']);
    }

    public function test_rejects_out_of_stock_item(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(0);

        $response = $this->postJson('/api/transactions', [
            'items' => [['menu_item_id' => $nasi->id, 'quantity' => 1]],
        ]);

        $response->assertUnprocessable();
        $this->assertStringContainsString('Nasi Goreng', $response->json('errors.items.0'));
        $this->assertSame(0, Transaction::count());
    }

    public function test_merges_duplicate_menu_item_ids_in_one_cart(): void
    {
        $this->loginAsCashier();
        $nasi = $this->nasiGoreng(3);

        // 2 + 2 = 4 is more than the 3 in stock, even though each line alone fits.
        $this->postJson('/api/transactions', [
            'items' => [
                ['menu_item_id' => $nasi->id, 'quantity' => 2],
                ['menu_item_id' => $nasi->id, 'quantity' => 2],
            ],
        ])->assertUnprocessable();
        $this->assertSame(0, Transaction::count());

        // Within stock, the duplicates become a single line of the summed quantity.
        $this->postJson('/api/transactions', [
            'items' => [
                ['menu_item_id' => $nasi->id, 'quantity' => 1],
                ['menu_item_id' => $nasi->id, 'quantity' => 2],
            ],
        ])->assertCreated()
            ->assertJsonCount(1, 'data.items')
            ->assertJsonPath('data.items.0.quantity', 3)
            ->assertJsonPath('data.total', 30000);
    }

    public function test_requires_authentication(): void
    {
        $this->postJson('/api/transactions', ['items' => []])->assertUnauthorized();
    }
}
