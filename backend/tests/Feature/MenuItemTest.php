<?php

namespace Tests\Feature;

use App\Models\MenuItem;
use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Laravel\Sanctum\Sanctum;
use Tests\TestCase;

class MenuItemTest extends TestCase
{
    use RefreshDatabase;

    private function createCashier(): User
    {
        return User::create([
            'name' => 'Kasir Kantin',
            'username' => 'kasir',
            'email' => 'kasir@example.test',
            'password' => 'kasir123',
        ]);
    }

    public function test_index_returns_all_seeded_items_with_stock(): void
    {
        MenuItem::create(['name' => 'Nasi Goreng', 'category' => 'food', 'price' => 10000, 'stock' => 15]);
        MenuItem::create(['name' => 'Es Teh Manis', 'category' => 'drink', 'price' => 3000, 'stock' => 40]);
        // Sold out, but the catalogue still lists it so the app can grey it out.
        $soldOut = MenuItem::create(['name' => 'Soto Ayam', 'category' => 'food', 'price' => 11000, 'stock' => 0]);

        Sanctum::actingAs($this->createCashier());

        $response = $this->getJson('/api/menu-items');

        $response->assertOk()
            ->assertJsonCount(3, 'data')
            ->assertJsonPath('data.0.name', 'Nasi Goreng')
            ->assertJsonPath('data.0.category', 'food')
            ->assertJsonPath('data.0.price', 10000)
            ->assertJsonPath('data.0.stock', 15)
            ->assertJsonPath('data.2.id', $soldOut->id)
            ->assertJsonPath('data.2.stock', 0)
            ->assertJsonStructure(['data' => [['id', 'name', 'category', 'price', 'stock']]])
            ->assertJsonMissingPath('data.0.image')
            ->assertJsonMissingPath('data.0.created_at');
    }

    public function test_index_requires_authentication(): void
    {
        $this->getJson('/api/menu-items')->assertUnauthorized();
    }
}
