<?php

namespace Database\Seeders;

use App\Models\MenuItem;
use App\Models\Transaction;
use App\Models\TransactionItem;
use Illuminate\Database\Seeder;

class SampleTransactionSeeder extends Seeder
{
    /**
     * Paid sample transactions so the history screen is usable right away.
     *
     * Dates are relative to the moment you seed (today, yesterday, ...), so the
     * default "today" view is never empty, whichever day you run this.
     *
     * These rows do NOT decrement stock. They are history, and the stock numbers
     * in MenuItemSeeder are already the current stock.
     */
    public function run(): void
    {
        // days ago, hour of day, [menu item name => quantity]
        $samples = [
            [0, 8, ['Nasi Goreng' => 2, 'Es Teh Manis' => 2]],
            [0, 10, ['Mie Ayam' => 1, 'Air Mineral' => 1]],
            [0, 12, ['Nasi Ayam Geprek' => 1, 'Es Jeruk' => 1, 'Pisang Goreng' => 2]],
            [1, 9, ['Bakso Kuah' => 2, 'Teh Hangat' => 2]],
            [1, 13, ['Batagor' => 1, 'Jus Alpukat' => 1]],
            [2, 11, ['Soto Ayam' => 1, 'Es Teh Manis' => 1]],
            [3, 10, ['Roti Bakar' => 2, 'Kopi Susu' => 2]],
        ];

        foreach ($samples as [$daysAgo, $hour, $lines]) {
            $paidAt = now()->subDays($daysAgo)->setTime($hour, 0);

            $transaction = Transaction::create([
                'status' => 'paid',
                'total' => 0, // filled in below, once the items are known
                'paid_at' => $paidAt,
            ]);
            // created_at is not mass assignable; keep it equal to paid_at.
            $transaction->created_at = $paidAt;
            $transaction->updated_at = $paidAt;

            $total = 0;
            foreach ($lines as $name => $quantity) {
                $menuItem = MenuItem::where('name', $name)->firstOrFail();
                $subtotal = $menuItem->price * $quantity;

                TransactionItem::create([
                    'transaction_id' => $transaction->id,
                    'menu_item_id' => $menuItem->id,
                    'quantity' => $quantity,
                    'price' => $menuItem->price, // price at purchase time
                    'subtotal' => $subtotal,
                ]);
                $total += $subtotal;
            }

            $transaction->total = $total;
            $transaction->save();
        }
    }
}
