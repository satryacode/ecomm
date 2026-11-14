<?php

namespace Tests\Feature;

use App\Models\User;
use Illuminate\Foundation\Testing\RefreshDatabase;
use Tests\TestCase;

class AuthTest extends TestCase
{
    use RefreshDatabase;

    /** Create the cashier directly (no seeder) so the test shows what it depends on. */
    private function createCashier(): User
    {
        // The `hashed` cast on User hashes the password for us.
        return User::create([
            'name' => 'Kasir Kantin',
            'username' => 'kasir',
            'email' => 'kasir@example.test',
            'password' => 'kasir123',
        ]);
    }

    public function test_login_with_valid_credentials_returns_token(): void
    {
        $user = $this->createCashier();

        $response = $this->postJson('/api/login', [
            'username' => 'kasir',
            'password' => 'kasir123',
        ]);

        $response->assertOk()
            ->assertJsonStructure(['token', 'user' => ['id', 'name', 'username']])
            ->assertJsonPath('user.id', $user->id)
            ->assertJsonPath('user.name', 'Kasir Kantin')
            ->assertJsonPath('user.username', 'kasir')
            ->assertJsonMissingPath('user.email')
            ->assertJsonMissingPath('user.password');

        $this->assertIsString($response->json('token'));
        $this->assertDatabaseCount('personal_access_tokens', 1);
    }

    public function test_login_with_wrong_password_returns_422(): void
    {
        $this->createCashier();

        $this->postJson('/api/login', [
            'username' => 'kasir',
            'password' => 'salah',
        ])
            ->assertStatus(422)
            ->assertJsonValidationErrors(['username'])
            ->assertJsonPath('errors.username.0', 'Username atau password salah.');

        $this->assertDatabaseCount('personal_access_tokens', 0);
    }

    public function test_login_with_unknown_username_returns_422(): void
    {
        $this->createCashier();

        $this->postJson('/api/login', [
            'username' => 'tidak-ada',
            'password' => 'kasir123',
        ])
            ->assertStatus(422)
            ->assertJsonPath('errors.username.0', 'Username atau password salah.');
    }

    public function test_login_is_rate_limited_after_five_attempts(): void
    {
        $this->createCashier();

        // The cache store is "array" in phpunit.xml and is rebuilt for every
        // test, so these attempts do not use up the budget of other tests.
        for ($attempt = 1; $attempt <= 5; $attempt++) {
            $this->postJson('/api/login', ['username' => 'kasir', 'password' => 'salah'])
                ->assertStatus(422);
        }

        $this->postJson('/api/login', ['username' => 'kasir', 'password' => 'salah'])
            ->assertStatus(429);
    }

    public function test_login_rejects_non_text_input_in_indonesian(): void
    {
        $this->postJson('/api/login', ['username' => ['x'], 'password' => ['y']])
            ->assertStatus(422)
            ->assertJsonPath('errors.username.0', 'Username harus berupa teks.')
            ->assertJsonPath('errors.password.0', 'Password harus berupa teks.');
    }

    public function test_logout_revokes_the_current_token(): void
    {
        $this->createCashier();

        $token = $this->postJson('/api/login', [
            'username' => 'kasir',
            'password' => 'kasir123',
        ])->json('token');

        $this->withToken($token)->postJson('/api/logout')->assertNoContent();

        $this->assertDatabaseCount('personal_access_tokens', 0);
    }

    public function test_logout_keeps_the_users_other_tokens(): void
    {
        $user = $this->createCashier();
        $tablet = $user->createToken('tablet')->plainTextToken;
        $user->createToken('browser');

        $this->withToken($tablet)->postJson('/api/logout')->assertNoContent();

        $this->assertDatabaseCount('personal_access_tokens', 1);
    }

    public function test_protected_route_without_token_returns_401(): void
    {
        $this->postJson('/api/logout')->assertUnauthorized();
    }
}
