<?php

namespace Database\Seeders;

use App\Models\MenuItem;
use Illuminate\Database\Seeder;

class MenuItemSeeder extends Seeder
{
    /**
     * The canteen catalogue: 12 food and 10 drinks. Prices are whole rupiah.
     */
    public function run(): void
    {
        $items = [
            // name, category, price, stock
            ['Nasi Goreng', 'food', 10000, 15],
            ['Nasi Ayam Geprek', 'food', 13000, 12],
            ['Mie Ayam', 'food', 12000, 10],
            ['Bakso Kuah', 'food', 12000, 10],
            ['Soto Ayam', 'food', 11000, 8],
            ['Batagor', 'food', 8000, 20],
            ['Siomay', 'food', 8000, 20],
            ['Risoles', 'food', 5000, 25],
            ['Lumpia', 'food', 5000, 25],
            ['Roti Bakar', 'food', 7000, 15],
            ['Pisang Goreng', 'food', 5000, 30],
            ['Tahu Isi', 'food', 4000, 30],

            ['Es Teh Manis', 'drink', 3000, 40],
            ['Es Jeruk', 'drink', 5000, 30],
            ['Teh Hangat', 'drink', 3000, 25],
            ['Es Susu Coklat', 'drink', 7000, 20],
            ['Jus Alpukat', 'drink', 10000, 12],
            ['Jus Mangga', 'drink', 10000, 12],
            ['Air Mineral', 'drink', 3000, 50],
            ['Susu Kotak', 'drink', 6000, 24],
            ['Kopi Susu', 'drink', 8000, 18],
            ['Yakult', 'drink', 4000, 30],
        ];

        foreach ($items as [$name, $category, $price, $stock]) {
            MenuItem::create([
                'name' => $name,
                'category' => $category,
                'price' => $price,
                'stock' => $stock,
            ]);
        }
    }
}
