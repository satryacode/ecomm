# CORS on menu photos under `artisan serve`

Status: DONE
Commit: `dbd2346` `fix(backend): send CORS headers on menu photos under artisan serve` (not pushed, not merged)
Branch: `feat/kantin-backend`

## Cause (verified)

`ServeCommand::serverCommand()` uses `base_path('server.php')` when it exists, else
`vendor/laravel/framework/src/Illuminate/Foundation/resources/server.php`. That default router
returns `false` for an existing file in `public/`, so PHP sends it and `HandleCors` never runs.

## Change

- `backend/server.php` (new): for a URI under `/images/` that resolves (`realpath`) to a
  `.jpg`/`.jpeg`/`.png`/`.webp` file inside `public/images`, sends it with
  `Access-Control-Allow-Origin: *`, `Content-Type`, `Content-Length`, and prints the framework's
  `URI:` log line so the `artisan serve` console still shows the path. Everything else is
  `return require` of the framework router.
- `backend/tests/Feature/DevServerCorsTest.php` (new): starts the PHP built-in server on a free
  port with the same router choice as `ServeCommand`, sends raw requests, stops it in `tearDown`.
- `backend/database/seeders/MenuItemSeeder.php`: comment reworded, no brand name.
- `README.md`: one line in "Menu photos" about the CORS header, the restart, and other web servers.

File location and `image_url` are unchanged.

## RED (before `server.php`)

```
   FAIL  Tests\Feature\DevServerCorsTest
  ⨯ an existing menu photo is served with cors headers                                                           4.48s
  ✓ other requests still go through the default router                                                           3.39s
  ✓ the images path cannot read outside public images                                                            2.89s
   FAILED  Tests\Feature\DevServerCorsTest > an existing menu photo is served with cors headers
  Failed asserting that null is identical to '*'.

  Tests:    1 failed, 2 passed (35 assertions)
```

The other two pass before the fix by design: they guard behaviour that must not change.

## Mutation check (folder check removed from `server.php`, then restored)

```
  ✓ an existing menu photo is served with cors headers                                                           1.33s
  ✓ other requests still go through the default router                                                           1.80s
  ⨯ the images path cannot read outside public images                                                            0.96s
  Expected: RAHASIA-DI-LUAR-IMAGES
  Not to contain: RAHASIA-DI-LUAR-IMAGES

  Tests:    1 failed, 2 passed (11 assertions)
```

## GREEN, full suite (`artisan test`, final code)

```
   PASS  Tests\Feature\CorsTest
  ✓ images path carries cors headers                                                                             0.05s

   PASS  Tests\Feature\DevServerCorsTest
  ✓ an existing menu photo is served with cors headers                                                           0.97s
  ✓ other requests still go through the default router                                                           1.89s
  ✓ the images path cannot read outside public images                                                            1.79s

  Tests:    84 passed (504 assertions)
  Duration: 12.84s
```

(Excerpt of the new and CORS tests plus the totals; all other tests passed.)

`pint --test` on the three PHP files: `{"tool":"pint","result":"passed"}`.

`grep -rniE "yakult|aqua|ultra milk|indomilk" backend/database/seeders backend/public mobile/lib`:
no output (exit 1). The migration lives in `backend/database/migrations`, outside these folders.

## Manual check: own `artisan serve --port=8123`, stopped afterwards

Child command line: `php.exe -S 127.0.0.1:8123 D:\Projects\ecomm\backend\server.php`.

```
HTTP/1.1 200 OK
Access-Control-Allow-Origin: *
Content-Type: image/jpeg
Content-Length: 34566
```

Downloaded bytes matched the file (SHA-256). HEAD gave the same headers. A missing photo gave 404
with `Access-Control-Allow-Origin: *`.

Traversal probes with `curl --path-as-is` (run before the log line was added; the matching logic is
unchanged). None returned `.env`, `composer.json`, PHP source or `win.ini` content:

```
/images/../../.env => 404
/images/..%2F..%2F.env => 404
/images/..%5C..%5C.env => 404
/images/%2e%2e%5c%2e%2e%5c.env => 404
/images/menu/..\..\..\.env => 404
/images/..%252F..%252F.env => 404
/images/menu/%00 => 404
/images/menu/nasi-goreng.jpg%00.php => 404
/images/..%2Findex.php => 404
/images/..%5Cindex.php => 404
/images/menu/nasi-goreng.jpg::$DATA => 200 text/html (the Laravel welcome page, via the framework router)
/images/menu/ => 404
/images/..%2F..%2Fcomposer.json => 404
/images/..%5C..%5Ccomposer.json => 404
/images/C:%5CWindows%5Cwin.ini => 404
```

## Concerns

1. The server already running on port 8000 (PID 15256, not touched) still uses the vendor router
   and still answers an existing photo without the header. `artisan serve` picks its router at
   start, so it must be restarted.
2. Not checked in Chrome with the Flutter web app; verified at the HTTP level only.
3. Tested with PHP 8.3.37 only (the plan names XAMPP's 8.2).
4. Only simple requests are covered. There is no preflight answer for existing photos; the app's
   `Image.network` passes no headers, so none is needed.
5. `progress.md` (modified) and `review-958b285..55745e9.diff` / `task-12-report.md` (untracked) in
   this folder are not part of this work and were left as they were.
