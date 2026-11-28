<?php

use Illuminate\Database\Migrations\Migration;
use Illuminate\Support\Facades\DB;

return new class extends Migration
{
    /**
     * Name -> photo filename, embedded here on purpose: a migration must not
     * depend on the seeder (the seeder can change independently of what the
     * live `ecomm` database still needs filled in). Keyed by the name the row
     * has TODAY in `ecomm` ('Yakult', not 'Minuman Yogurt').
     */
    private function map(): array
    {
        return [
            'Nasi Goreng' => 'nasi-goreng.jpg',
            'Nasi Ayam Geprek' => 'nasi-ayam-geprek.jpg',
            'Mie Ayam' => 'mie-ayam.jpg',
            'Bakso Kuah' => 'bakso-kuah.jpg',
            'Soto Ayam' => 'soto-ayam.jpg',
            'Batagor' => 'batagor.jpg',
            'Siomay' => 'siomay.jpg',
            'Risoles' => 'risoles.jpg',
            'Lumpia' => 'lumpia.jpg',
            'Roti Bakar' => 'roti-bakar.jpg',
            'Pisang Goreng' => 'pisang-goreng.jpg',
            'Tahu Isi' => 'tahu-isi.jpg',
            'Es Teh Manis' => 'es-teh-manis.jpg',
            'Es Jeruk' => 'es-jeruk.jpg',
            'Teh Hangat' => 'teh-hangat.jpg',
            'Es Susu Coklat' => 'es-susu-coklat.jpg',
            'Jus Alpukat' => 'jus-alpukat.jpg',
            'Jus Mangga' => 'jus-mangga.jpg',
            'Air Mineral' => 'air-mineral.jpg',
            'Susu Kotak' => null,
            'Kopi Susu' => 'kopi-susu.jpg',
            'Yakult' => 'minuman-yogurt.jpg',
        ];
    }

    /**
     * Fills `image` by name FIRST, then renames Yakult -> Minuman Yogurt.
     * Ordering matters: if the rename ran first, the lookup for 'Yakult'
     * below would find nothing and that row would stay without a photo.
     */
    public function up(): void
    {
        foreach ($this->map() as $name => $file) {
            if ($file === null) {
                continue;
            }

            DB::table('menu_items')->where('name', $name)->update(['image' => $file]);
        }

        DB::table('menu_items')->where('name', 'Yakult')->update(['name' => 'Minuman Yogurt']);
    }

    public function down(): void
    {
        DB::table('menu_items')->where('name', 'Minuman Yogurt')->update(['name' => 'Yakult']);

        foreach (array_keys($this->map()) as $name) {
            DB::table('menu_items')->where('name', $name)->update(['image' => null]);
        }
    }
};
