<?php

namespace Database\Seeders;

use App\Models\User;
use Illuminate\Database\Seeder;
use Illuminate\Support\Facades\Hash;

class CashierSeeder extends Seeder
{
    /**
     * The one shared cashier account (a local teaching account, not for production).
     */
    public function run(): void
    {
        User::create([
            'name' => 'Kasir Kantin',
            'username' => 'kasir',
            'email' => 'kasir@kantin.test',
            'password' => Hash::make('kasir123'),
        ]);
    }
}
