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
            ->assertJsonStructure(['data' => [['id', 'name', 'category', 'price', 'stock', 'image_url']]])
            ->assertJsonMissingPath('data.0.image')
            ->assertJsonMissingPath('data.0.created_at');
    }

    public function test_index_requires_authentication(): void
    {
        $this->getJson('/api/menu-items')->assertUnauthorized();
    }

    public function test_image_url_is_built_from_the_request_host(): void
    {
        MenuItem::create(['name' => 'Nasi Goreng', 'category' => 'food', 'price' => 10000, 'stock' => 15, 'image' => 'nasi-goreng.jpg']);
        Sanctum::actingAs($this->createCashier());

        $this->getJson('http://localhost:8000/api/menu-items')
            ->assertOk()
            ->assertJsonPath('data.0.image_url', 'http://localhost:8000/images/menu/nasi-goreng.jpg')
            ->assertJsonMissingPath('data.0.image');
    }

    public function test_image_url_is_null_when_item_has_no_photo(): void
    {
        MenuItem::create(['name' => 'Es Teh', 'category' => 'drink', 'price' => 3000, 'stock' => 5]);
        Sanctum::actingAs($this->createCashier());

        $this->getJson('/api/menu-items')->assertOk()->assertJsonPath('data.0.image_url', null);
    }

    public function test_image_url_follows_a_different_host(): void
    {
        MenuItem::create(['name' => 'Nasi Goreng', 'category' => 'food', 'price' => 10000, 'stock' => 15, 'image' => 'nasi-goreng.jpg']);
        Sanctum::actingAs($this->createCashier());

        $this->getJson('http://192.168.1.5:8000/api/menu-items')
            ->assertJsonPath('data.0.image_url', 'http://192.168.1.5:8000/images/menu/nasi-goreng.jpg');
    }
}
