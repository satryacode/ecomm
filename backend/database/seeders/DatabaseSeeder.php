<?php

namespace Database\Seeders;

use Illuminate\Database\Seeder;

class DatabaseSeeder extends Seeder
{
    /**
     * Seed the application's database. Order matters: the sample
     * transactions need the menu items to exist.
     */
    public function run(): void
    {
        $this->call([
            CashierSeeder::class,
            MenuItemSeeder::class,
            SampleTransactionSeeder::class,
        ]);
    }
}
