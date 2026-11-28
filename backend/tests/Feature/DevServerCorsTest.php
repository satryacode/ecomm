<?php

namespace Tests\Feature;

use Symfony\Component\Process\Process;
use Tests\TestCase;

/**
 * Real requests against the PHP built-in server, started the way `artisan serve`
 * starts it. An in-process test cannot see this: the web server decides whether
 * Laravel (and its CORS middleware) runs at all for a file in public/.
 */
class DevServerCorsTest extends TestCase
{
    private ?Process $server = null;

    private int $port;

    private ?string $probe = null;

    protected function setUp(): void
    {
        parent::setUp();

        // Ask the OS for a free port, then hand it to the server.
        $socket = stream_socket_server('tcp://127.0.0.1:0');
        $this->port = (int) substr(strrchr(stream_socket_get_name($socket, false), ':'), 1);
        fclose($socket);

        // The same router choice as Illuminate\Foundation\Console\ServeCommand.
        $router = file_exists(base_path('server.php'))
            ? base_path('server.php')
            : base_path('vendor/laravel/framework/src/Illuminate/Foundation/resources/server.php');

        $this->server = new Process([PHP_BINARY, '-S', "127.0.0.1:{$this->port}", $router], public_path());
        $this->server->disableOutput();
        $this->server->start();

        $deadline = microtime(true) + 10;

        while (! ($connection = @fsockopen('127.0.0.1', $this->port, $errno, $error, 0.2))) {
            if (! $this->server->isRunning() || microtime(true) > $deadline) {
                $this->fail("The PHP built-in server did not start on port {$this->port}.");
            }

            usleep(50_000);
        }

        fclose($connection);
    }

    protected function tearDown(): void
    {
        $this->server?->stop(0);

        if ($this->probe !== null) {
            @unlink($this->probe);
        }

        parent::tearDown();
    }

    public function test_an_existing_menu_photo_is_served_with_cors_headers(): void
    {
        [$status, $headers, $body] = $this->request('/images/menu/nasi-goreng.jpg');

        $this->assertSame(200, $status);
        $this->assertSame('*', $headers['access-control-allow-origin'] ?? null);
        $this->assertSame('image/jpeg', $headers['content-type'] ?? null);
        $this->assertSame(file_get_contents(public_path('images/menu/nasi-goreng.jpg')), $body);
    }

    public function test_other_requests_still_go_through_the_default_router(): void
    {
        // A missing photo reaches Laravel, which answers 404 with its own CORS header.
        [$status, $headers] = $this->request('/images/menu/tidak-ada.jpg');

        $this->assertSame(404, $status);
        $this->assertSame('*', $headers['access-control-allow-origin'] ?? null);

        // An existing file outside /images is served by PHP itself, as before.
        [$status, $headers, $body] = $this->request('/robots.txt');

        $this->assertSame(200, $status);
        $this->assertArrayNotHasKey('access-control-allow-origin', $headers);
        $this->assertSame(file_get_contents(public_path('robots.txt')), $body);

        // And application routes still boot Laravel.
        [$status] = $this->request('/up');

        $this->assertSame(200, $status);
    }

    public function test_the_images_path_cannot_read_outside_public_images(): void
    {
        // A file with an allowed extension, so only the folder check can refuse it.
        $this->probe = storage_path('framework/traversal-probe.jpg');
        file_put_contents($this->probe, 'RAHASIA-DI-LUAR-IMAGES');

        $paths = [
            '/images/../../storage/framework/traversal-probe.jpg',
            '/images/..%2F..%2Fstorage%2Fframework%2Ftraversal-probe.jpg',
            '/images/%2e%2e/%2e%2e/storage/framework/traversal-probe.jpg',
            '/images/..%5C..%5Cstorage%5Cframework%5Ctraversal-probe.jpg',
            '/images/menu/..\\..\\..\\storage\\framework\\traversal-probe.jpg',
            '/images/..%2F..%2Fcomposer.json',
            '/images/..%5C..%5Ccomposer.json',
            '/images/..%2Findex.php',
            '/images/..%5Cindex.php',
        ];

        foreach ($paths as $path) {
            [, , $body] = $this->request($path);

            $this->assertStringNotContainsString('RAHASIA-DI-LUAR-IMAGES', $body, $path);
            $this->assertStringNotContainsString('"require"', $body, $path);
            $this->assertStringNotContainsString('<?php', $body, $path);
        }
    }

    /**
     * Send the path byte for byte: HTTP clients tidy up "../" before sending.
     *
     * @return array{0: int, 1: array<string, string>, 2: string}
     */
    private function request(string $path): array
    {
        $connection = fsockopen('127.0.0.1', $this->port, $errno, $error, 5);
        stream_set_timeout($connection, 10);

        fwrite($connection, "GET {$path} HTTP/1.0\r\n"
            ."Host: 127.0.0.1:{$this->port}\r\n"
            ."Origin: http://localhost:5173\r\n"
            ."Connection: close\r\n\r\n");

        $response = stream_get_contents($connection);
        fclose($connection);

        [$head, $body] = explode("\r\n\r\n", $response, 2) + [1 => ''];
        $lines = explode("\r\n", $head);
        $status = (int) (explode(' ', array_shift($lines))[1] ?? 0);

        $headers = [];

        foreach ($lines as $line) {
            [$name, $value] = explode(':', $line, 2);
            $headers[strtolower($name)] = trim($value);
        }

        return [$status, $headers, $body];
    }
}
