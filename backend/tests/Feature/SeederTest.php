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

    public function test_no_trademark_names_are_seeded(): void
    {
        $this->seed();

        $this->assertSame(0, MenuItem::where('name', 'Yakult')->count());

        $yogurt = MenuItem::where('name', 'Minuman Yogurt')->first();
        $this->assertNotNull($yogurt);
        $this->assertSame(4000, $yogurt->price);
        $this->assertSame(30, $yogurt->stock);
        $this->assertSame('drink', $yogurt->category);
    }

    public function test_every_seeded_image_file_exists_and_is_small(): void
    {
        $this->seed();

        $items = MenuItem::whereNotNull('image')->get();
        $this->assertGreaterThan(0, $items->count());

        foreach ($items as $item) {
            $path = public_path('images/menu/'.$item->image);
            $this->assertFileExists($path, "Missing photo for {$item->name}: {$item->image}");
            $this->assertLessThanOrEqual(150 * 1024, filesize($path), "Photo for {$item->name} exceeds 150 KB: {$item->image}");
        }
    }

    public function test_every_photo_is_attributed(): void
    {
        $this->seed();

        $attribution = file_get_contents(database_path('seeders/FOTO-SUMBER.md'));

        $items = MenuItem::whereNotNull('image')->get();
        $this->assertGreaterThan(0, $items->count());

        foreach ($items as $item) {
            $this->assertStringContainsString($item->image, $attribution, "FOTO-SUMBER.md is missing the file {$item->image}");
            $this->assertStringContainsString($item->name, $attribution, "FOTO-SUMBER.md is missing the item {$item->name}");
        }
    }

    public function test_no_orphan_photo_files(): void
    {
        $this->seed();

        $seededImages = MenuItem::whereNotNull('image')->pluck('image')->all();

        $folder = public_path('images/menu');
        $files = array_values(array_diff(scandir($folder), ['.', '..']));

        $this->assertNotEmpty($files);

        foreach ($files as $file) {
            $this->assertContains($file, $seededImages, "{$file} exists in the photo folder but no seeded row references it");
        }
    }
}
