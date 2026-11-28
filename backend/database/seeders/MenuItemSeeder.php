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
            // name, category, price, stock, image
            ['Nasi Goreng', 'food', 10000, 15, 'nasi-goreng.jpg'],
            ['Nasi Ayam Geprek', 'food', 13000, 12, 'nasi-ayam-geprek.jpg'],
            ['Mie Ayam', 'food', 12000, 10, 'mie-ayam.jpg'],
            ['Bakso Kuah', 'food', 12000, 10, 'bakso-kuah.jpg'],
            ['Soto Ayam', 'food', 11000, 8, 'soto-ayam.jpg'],
            ['Batagor', 'food', 8000, 20, 'batagor.jpg'],
            ['Siomay', 'food', 8000, 20, 'siomay.jpg'],
            ['Risoles', 'food', 5000, 25, 'risoles.jpg'],
            ['Lumpia', 'food', 5000, 25, 'lumpia.jpg'],
            ['Roti Bakar', 'food', 7000, 15, 'roti-bakar.jpg'],
            ['Pisang Goreng', 'food', 5000, 30, 'pisang-goreng.jpg'],
            ['Tahu Isi', 'food', 4000, 30, 'tahu-isi.jpg'],

            ['Es Teh Manis', 'drink', 3000, 40, 'es-teh-manis.jpg'],
            ['Es Jeruk', 'drink', 5000, 30, 'es-jeruk.jpg'],
            ['Teh Hangat', 'drink', 3000, 25, 'teh-hangat.jpg'],
            ['Es Susu Coklat', 'drink', 7000, 20, 'es-susu-coklat.jpg'],
            ['Jus Alpukat', 'drink', 10000, 12, 'jus-alpukat.jpg'],
            ['Jus Mangga', 'drink', 10000, 12, 'jus-mangga.jpg'],
            ['Air Mineral', 'drink', 3000, 50, 'air-mineral.jpg'],
            ['Susu Kotak', 'drink', 6000, 24, null],
            ['Kopi Susu', 'drink', 8000, 18, 'kopi-susu.jpg'],
            // New clones never see "Yakult" — that trademark name only ever
            // existed in the real ecomm database, fixed by a one-off migration.
            ['Minuman Yogurt', 'drink', 4000, 30, 'minuman-yogurt.jpg'],
        ];

        foreach ($items as [$name, $category, $price, $stock, $image]) {
            MenuItem::create([
                'name' => $name,
                'category' => $category,
                'price' => $price,
                'stock' => $stock,
                'image' => $image,
            ]);
        }
    }
}
