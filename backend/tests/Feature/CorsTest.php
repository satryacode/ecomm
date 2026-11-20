<?php

namespace Tests\Feature;

use Tests\TestCase;

class CorsTest extends TestCase
{
    public function test_images_path_carries_cors_headers(): void
    {
        $response = $this->get('/images/menu/x.jpg', ['Origin' => 'http://localhost:5173']);

        $response->assertHeader('Access-Control-Allow-Origin', '*');
    }
}
