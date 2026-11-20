<?php

namespace Tests\Feature;

use App\Models\MenuItem;
use App\Models\Transaction;
use App\Models\TransactionItem;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Illuminate\Support\Facades\Schema;
use Tests\TestCase;

class SchemaTest extends TestCase
{
    use RefreshDatabase;

    public function test_menu_item_can_be_created_with_category_and_stock(): void
    {
        // Proves tests run against the test database, not the development one.
        $this->assertSame('ecomm_test', DB::connection()->getDatabaseName());

        $item = MenuItem::create([
            'name' => 'Nasi Goreng',
            'category' => 'food',
            'price' => 12000,
            'stock' => 20,
        ]);

        $fresh = MenuItem::find($item->id);
        $this->assertSame('Nasi Goreng', $fresh->name);
        $this->assertSame('food', $fresh->category);
        $this->assertSame(12000, $fresh->price);
        $this->assertSame(20, $fresh->stock);
    }

    public function test_transaction_defaults_to_pending_status(): void
    {
        $transaction = Transaction::create(['total' => 24000]);

        $fresh = Transaction::find($transaction->id);
        $this->assertSame('pending', $fresh->status);
        $this->assertSame(Transaction::STATUS_PENDING, $fresh->status);
        $this->assertNull($fresh->paid_at);
    }

    public function test_transaction_has_many_items(): void
    {
        $menuItem = MenuItem::create(['name' => 'Es Teh', 'category' => 'drink', 'price' => 5000, 'stock' => 10]);
        $transaction = Transaction::create(['total' => 10000]);

        TransactionItem::create([
            'transaction_id' => $transaction->id,
            'menu_item_id' => $menuItem->id,
            'quantity' => 2,
            'price' => 5000,
            'subtotal' => 10000,
        ]);

        $this->assertCount(1, $transaction->items);
        $this->assertSame(10000, $transaction->items->first()->subtotal);
    }

    public function test_transaction_item_belongs_to_menu_item(): void
    {
        $menuItem = MenuItem::create(['name' => 'Es Teh', 'category' => 'drink', 'price' => 5000, 'stock' => 10]);
        $transaction = Transaction::create(['total' => 5000]);

        $line = TransactionItem::create([
            'transaction_id' => $transaction->id,
            'menu_item_id' => $menuItem->id,
            'quantity' => 1,
            'price' => 5000,
            'subtotal' => 5000,
        ]);

        $this->assertSame($menuItem->id, $line->menuItem->id);
        $this->assertSame($transaction->id, $line->transaction->id);
    }

    public function test_user_factory_creates_a_user_with_a_username(): void
    {
        $user = User::factory()->create();

        $this->assertDatabaseHas('users', ['id' => $user->id]);
        $this->assertNotNull($user->fresh()->username);
    }

    public function test_menu_items_has_a_nullable_image_column(): void
    {
        $this->assertTrue(Schema::hasColumn('menu_items', 'image'));

        $item = MenuItem::create(['name' => 'Es Teh', 'category' => 'drink', 'price' => 5000, 'stock' => 1]);
        $this->assertNull($item->fresh()->image);

        $item->update(['image' => 'es-teh.jpg']);
        $this->assertSame('es-teh.jpg', $item->fresh()->image);
    }
}
