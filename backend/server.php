<?php

/*
 * Router for `php artisan serve`, which uses this file instead of the
 * framework's own one because it exists.
 *
 * The framework router lets PHP send any existing file in public/ by itself, so
 * Laravel never runs and no CORS header is added. The Flutter web app lives on
 * another origin, so the menu photos need that header: send them from here.
 * Everything else goes to the framework router, unchanged.
 */

$uri = urldecode(parse_url($_SERVER['REQUEST_URI'], PHP_URL_PATH) ?? '');

// Only these types are sent from here, so a PHP file never is.
$types = [
    'jpg' => 'image/jpeg',
    'jpeg' => 'image/jpeg',
    'png' => 'image/png',
    'webp' => 'image/webp',
];

// The working directory is public/, the same assumption the framework makes.
if (str_starts_with($uri, '/images/') && is_file($file = getcwd().$uri)) {
    // realpath() resolves every "../", so the prefix check cannot be walked around.
    $file = realpath($file);
    $type = $types[strtolower(pathinfo($file, PATHINFO_EXTENSION))] ?? null;

    if ($type !== null && str_starts_with($file, realpath(getcwd().'/images').DIRECTORY_SEPARATOR)) {
        header('Access-Control-Allow-Origin: *');
        header('Content-Type: '.$type);
        header('Content-Length: '.filesize($file));
        readfile($file);

        // The line the framework router prints, so `artisan serve` shows the path.
        file_put_contents('php://stdout', '['.date('D M j H:i:s Y')."] {$_SERVER['REMOTE_ADDR']}:{$_SERVER['REMOTE_PORT']} [{$_SERVER['REQUEST_METHOD']}] URI: $uri\n");

        return true;
    }
}

return require __DIR__.'/vendor/laravel/framework/src/Illuminate/Foundation/resources/server.php';
