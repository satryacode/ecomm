<?php

namespace Tests\Feature;

use App\Models\MenuItem;
use App\Models\Transaction;
use App\Models\TransactionItem;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Illuminate\Support\Facades\DB;
use Tests\TestCase;

class MenuImageMigrationTest extends TestCase
{
    use RefreshDatabase;

    private function migrationFile(): string
    {
        return database_path('migrations/2026_11_18_100001_fill_menu_item_images_and_rename_yakult.php');
    }

    public function test_fills_images_and_renames_yakult(): void
    {
        MenuItem::create(['name' => 'Yakult', 'category' => 'drink', 'price' => 4000, 'stock' => 30, 'image' => null]);

        $m = require $this->migrationFile();
        $m->up();

        $this->assertSame(0, MenuItem::where('name', 'Yakult')->count());

        $yogurt = MenuItem::where('name', 'Minuman Yogurt')->first();
        $this->assertNotNull($yogurt);
        $this->assertNotNull($yogurt->image);
    }

    public function test_touches_no_transaction_rows(): void
    {
        $menuItem = MenuItem::create(['name' => 'Yakult', 'category' => 'drink', 'price' => 4000, 'stock' => 30, 'image' => null]);
        $transaction = Transaction::create(['status' => 'paid', 'total' => 4000, 'paid_at' => now()]);
        TransactionItem::create([
            'transaction_id' => $transaction->id,
            'menu_item_id' => $menuItem->id,
            'quantity' => 1,
            'price' => 4000,
            'subtotal' => 4000,
        ]);

        $transactionsBefore = DB::table('transactions')->get()->toArray();
        $transactionItemsBefore = DB::table('transaction_items')->get()->toArray();

        $m = require $this->migrationFile();
        $m->up();

        $transactionsAfter = DB::table('transactions')->get()->toArray();
        $transactionItemsAfter = DB::table('transaction_items')->get()->toArray();

        $this->assertEquals($transactionsBefore, $transactionsAfter);
        $this->assertEquals($transactionItemsBefore, $transactionItemsAfter);
    }

    public function test_is_safe_on_an_empty_database(): void
    {
        $this->assertSame(0, MenuItem::count());

        $m = require $this->migrationFile();
        $m->up();
        $this->assertSame(0, MenuItem::count());

        $m->down();
        $this->assertSame(0, MenuItem::count());
    }

    public function test_down_restores_the_old_name_and_clears_images(): void
    {
        MenuItem::create(['name' => 'Yakult', 'category' => 'drink', 'price' => 4000, 'stock' => 30, 'image' => null]);
        MenuItem::create(['name' => 'Nasi Goreng', 'category' => 'food', 'price' => 10000, 'stock' => 15, 'image' => null]);

        $m = require $this->migrationFile();
        $m->up();
        $m->down();

        $this->assertSame(0, MenuItem::where('name', 'Minuman Yogurt')->count());
        $yakult = MenuItem::where('name', 'Yakult')->first();
        $this->assertNotNull($yakult);
        $this->assertNull($yakult->image);

        $nasiGoreng = MenuItem::where('name', 'Nasi Goreng')->first();
        $this->assertNotNull($nasiGoreng);
        $this->assertNull($nasiGoreng->image);
    }

    public function test_migration_map_matches_the_seeder(): void
    {
        $this->seed();

        $snapshot = MenuItem::query()->orderBy('name')->pluck('image', 'name')->all();

        // Undo what the seeder already did, so up() has to redo it from scratch.
        MenuItem::query()->update(['image' => null]);
        MenuItem::where('name', 'Minuman Yogurt')->update(['name' => 'Yakult']);

        $m = require $this->migrationFile();
        $m->up();

        $after = MenuItem::query()->orderBy('name')->pluck('image', 'name')->all();

        $this->assertEquals($snapshot, $after);
    }
}
